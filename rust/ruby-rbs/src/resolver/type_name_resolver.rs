use std::collections::HashMap;
use std::hash::BuildHasherDefault;

use crate::environment::{ClassDeclEntry, Environment};
use crate::ids::{IdHashMap, IdHashSet, IdSliceHasher, SymbolId, TypeName, TypeNameTag};
use crate::interners::Interners;
use crate::type_name::Kind;

#[derive(Copy, Clone, Debug, PartialEq, Eq, Hash)]
pub enum Unresolved {
    Unknown,
    Cyclic,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct AliasTarget {
    pub name: TypeName,
    pub context: Vec<TypeName>,
}

type Cache = HashMap<
    Box<[TypeName]>,
    IdHashMap<TypeNameTag, Option<TypeName>>,
    BuildHasherDefault<IdSliceHasher>,
>;

pub struct TypeNameResolver {
    all_names: IdHashSet<TypeNameTag>,
    aliases: IdHashMap<TypeNameTag, AliasTarget>,
    cache: Cache,
    #[cfg(test)]
    namespace_call_budget: Option<std::sync::atomic::AtomicUsize>,
}

impl TypeNameResolver {
    pub fn new(
        all_names: impl IntoIterator<Item = TypeName>,
        aliases: impl IntoIterator<Item = (TypeName, AliasTarget)>,
    ) -> Self {
        Self {
            all_names: all_names.into_iter().collect(),
            aliases: aliases.into_iter().collect(),
            cache: Cache::default(),
            #[cfg(test)]
            namespace_call_budget: None,
        }
    }

    #[must_use]
    pub fn build(env: &Environment) -> Self {
        let all_names = env
            .class_entries()
            .map(ClassDeclEntry::name)
            .chain(env.interface_entries().map(|e| e.name))
            .chain(env.type_alias_entries().map(|e| e.name));
        let aliases = env.class_alias_entries().map(|entry| {
            let single = entry.as_single();
            let mut context: Vec<_> = env.context_names(env.context_of(single.decl)).collect();
            context.reverse();
            (
                single.name,
                AliasTarget {
                    name: env.alias_old_name(entry),
                    context,
                },
            )
        });
        Self::new(all_names, aliases)
    }

    pub fn resolve(
        &mut self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
    ) -> Option<TypeName> {
        if self.is_known_absolute(interners, name) {
            return Some(name);
        }
        if let Some(&cached) = self.cached(context, name) {
            return cached;
        }
        let resolved = self.resolve_uncached(interners, name, context);
        self.store(context, name, resolved);
        resolved
    }

    pub fn resolve_namespace(
        &mut self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
    ) -> Result<TypeName, Unresolved> {
        if self.is_known_absolute(interners, name) {
            return Ok(name);
        }
        assert!(
            is_class(interners, name),
            "Type name must be a class name: {}",
            display(interners, name)
        );
        if let Some(&cached) = self.cached(context, name) {
            return cached.ok_or(Unresolved::Unknown);
        }
        let namespace =
            self.resolve_namespace_uncached(interners, name, context, &mut IdHashSet::default())?;
        self.store(context, name, Some(namespace));
        Ok(namespace)
    }

    fn is_known_absolute(&self, interners: &Interners, name: TypeName) -> bool {
        interners.type_names.is_absolute(name) && self.all_names.contains(&name)
    }

    fn cached(&self, context: &[TypeName], name: TypeName) -> Option<&Option<TypeName>> {
        self.cache.get(context)?.get(&name)
    }

    fn store(&mut self, context: &[TypeName], name: TypeName, resolved: Option<TypeName>) {
        if let Some(inner) = self.cache.get_mut(context) {
            inner.insert(name, resolved);
            return;
        }
        let mut inner = IdHashMap::default();
        inner.insert(name, resolved);
        self.cache.insert(context.into(), inner);
    }

    fn resolve_uncached(
        &self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
    ) -> Option<TypeName> {
        if is_class(interners, name) {
            return self
                .resolve_namespace_uncached(interners, name, context, &mut IdHashSet::default())
                .ok();
        }
        let names = &interners.type_names;
        let namespace = names.parent(name).expect("type name must not be a root");
        let last = names
            .last_segment(name)
            .expect("type name must not be a root");
        if names.is_root(namespace) {
            if names.is_absolute(name) {
                return None;
            }
            return self.resolve_head(interners, last, context);
        }
        let namespace = self
            .resolve_namespace_uncached(interners, namespace, context, &mut IdHashSet::default())
            .ok()?;
        let resolved = names.child_id(namespace, last);
        self.all_names.contains(&resolved).then_some(resolved)
    }

    fn resolve_namespace_uncached(
        &self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
        visited: &mut IdHashSet<TypeNameTag>,
    ) -> Result<TypeName, Unresolved> {
        let names = &interners.type_names;
        #[cfg(test)]
        if let Some(budget) = &self.namespace_call_budget {
            let remaining = budget.fetch_sub(1, std::sync::atomic::Ordering::Relaxed);
            assert!(remaining > 0, "namespace call budget exceeded");
        }

        let mut tail = Vec::new();
        let mut current = name;
        let head = loop {
            let segment = names
                .last_segment(current)
                .expect("class name has segments");
            let parent = names.parent(current).expect("class name has segments");
            if names.is_root(parent) {
                break segment;
            }
            tail.push(segment);
            current = parent;
        };
        let head = if names.is_absolute(name) {
            let candidate = names.child_id(names.absolute_root(), head);
            self.is_namespace(candidate).then_some(candidate)
        } else {
            self.resolve_head_namespace(interners, head, context)
        };
        let mut namespace = head.ok_or(Unresolved::Unknown)?;
        if let Some(target) = self.aliases.get(&namespace) {
            namespace = self.normalize_namespace(interners, namespace, target, visited)?;
        }

        for segment in tail.into_iter().rev() {
            let child = names.child_id(namespace, segment);
            namespace = if self.all_names.contains(&child) {
                child
            } else if let Some(target) = self.aliases.get(&child) {
                self.normalize_namespace(interners, child, target, visited)?
            } else {
                return Err(Unresolved::Unknown);
            };
        }
        Ok(namespace)
    }

    fn normalize_namespace(
        &self,
        interners: &Interners,
        alias: TypeName,
        target: &AliasTarget,
        visited: &mut IdHashSet<TypeNameTag>,
    ) -> Result<TypeName, Unresolved> {
        if !visited.insert(alias) {
            return Err(Unresolved::Cyclic);
        }
        let resolved =
            self.resolve_namespace_uncached(interners, target.name, &target.context, visited);
        visited.remove(&alias);
        resolved
    }

    fn resolve_head(
        &self,
        interners: &Interners,
        head: SymbolId,
        context: &[TypeName],
    ) -> Option<TypeName> {
        self.find_in_context(interners, head, context, |name| {
            self.all_names.contains(&name)
        })
    }

    fn resolve_head_namespace(
        &self,
        interners: &Interners,
        head: SymbolId,
        context: &[TypeName],
    ) -> Option<TypeName> {
        self.find_in_context(interners, head, context, |name| self.is_namespace(name))
    }

    fn find_in_context(
        &self,
        interners: &Interners,
        head: SymbolId,
        context: &[TypeName],
        accepts: impl Fn(TypeName) -> bool,
    ) -> Option<TypeName> {
        let names = &interners.type_names;
        for &inner in context.iter().rev() {
            assert!(
                self.all_names.contains(&inner),
                "Context must be normalized: {}",
                display(interners, inner)
            );
            let candidate = names.child_id(inner, head);
            if accepts(candidate) {
                return Some(candidate);
            }
        }
        let candidate = names.child_id(names.absolute_root(), head);
        accepts(candidate).then_some(candidate)
    }

    fn is_namespace(&self, name: TypeName) -> bool {
        self.all_names.contains(&name) || self.aliases.contains_key(&name)
    }
}

fn is_class(interners: &Interners, name: TypeName) -> bool {
    interners.type_names.kind(name, &interners.strings) == Some(Kind::Class)
}

fn display(interners: &Interners, name: TypeName) -> String {
    interners.type_names.display(name, &interners.strings)
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Fixture {
        interners: Interners,
    }

    impl Fixture {
        fn new() -> Self {
            Self {
                interners: Interners::new(),
            }
        }

        fn name(&mut self, source: &str) -> TypeName {
            self.interners
                .type_names
                .parse(&mut self.interners.strings, source)
        }

        fn names(&mut self, sources: &[&str]) -> Vec<TypeName> {
            sources.iter().map(|s| self.name(s)).collect()
        }

        fn resolver(
            &mut self,
            names: &[&str],
            aliases: &[(&str, &str, &[&str])],
        ) -> TypeNameResolver {
            let all_names = self.names(names);
            let aliases = aliases
                .iter()
                .map(|(alias, old_name, context)| {
                    let target = AliasTarget {
                        name: self.name(old_name),
                        context: self.names(context),
                    };
                    (self.name(alias), target)
                })
                .collect::<Vec<_>>();
            TypeNameResolver::new(all_names, aliases)
        }

        fn resolve(
            &mut self,
            resolver: &mut TypeNameResolver,
            name: &str,
            context: &[&str],
        ) -> Option<String> {
            let name = self.name(name);
            let context = self.names(context);
            resolver
                .resolve(&self.interners, name, &context)
                .map(|n| display(&self.interners, n))
        }

        fn resolve_namespace(
            &mut self,
            resolver: &mut TypeNameResolver,
            name: &str,
            context: &[&str],
        ) -> Result<String, Unresolved> {
            let name = self.name(name);
            let context = self.names(context);
            resolver
                .resolve_namespace(&self.interners, name, &context)
                .map(|n| display(&self.interners, n))
        }
    }

    fn some(name: &str) -> Option<String> {
        Some(name.to_owned())
    }

    #[test]
    fn resolves_multiple_segments_in_one_namespace_call() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::A", "::A::B", "::A::B::C", "::A::B::C::D"], &[]);
        r.namespace_call_budget = Some(1.into());

        assert_eq!(f.resolve(&mut r, "A::B::C::D", &[]), some("::A::B::C::D"));
    }

    #[test]
    fn resolves_head_and_nested_aliases_in_one_call_per_target() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &["::A", "::A::B", "::C", "::C::D", "::C::D::E"],
            &[("::Head", "::A::B", &[]), ("::A::B::Nested", "::C::D", &[])],
        );
        r.namespace_call_budget = Some(3.into());

        assert_eq!(f.resolve(&mut r, "Head::Nested::E", &[]), some("::C::D::E"));
    }

    #[test]
    fn unknown_segment_after_alias_stops_resolution() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::A", "::A::B"], &[("::Head", "::A::B", &[])]);
        r.namespace_call_budget = Some(2.into());

        assert_eq!(
            f.resolve_namespace(&mut r, "Head::Missing::E", &[]),
            Err(Unresolved::Unknown)
        );
    }

    #[test]
    fn resolve() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::Bar", "::Foo::Bar::Baz", "::Bar"], &[]);

        assert_eq!(f.resolve(&mut r, "::Foo", &[]), some("::Foo"));
        assert_eq!(f.resolve(&mut r, "Foo", &[]), some("::Foo"));
        assert_eq!(f.resolve(&mut r, "Bar", &[]), some("::Bar"));
        assert_eq!(f.resolve(&mut r, "Baz", &[]), None);

        assert_eq!(f.resolve(&mut r, "Foo", &["::Foo"]), some("::Foo"));
        assert_eq!(f.resolve(&mut r, "Bar", &["::Foo"]), some("::Foo::Bar"));
        assert_eq!(
            f.resolve(&mut r, "Bar::Baz", &["::Foo"]),
            some("::Foo::Bar::Baz")
        );

        assert_eq!(
            f.resolve(&mut r, "Bar", &["::Foo::Bar::Baz"]),
            some("::Bar")
        );
    }

    #[test]
    fn resolve_absolute_name_in_context() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::Bar", "::Foo::_Bar", "::Foo::baz"], &[]);
        let context = ["::Foo"];

        assert_eq!(f.resolve(&mut r, "Bar", &context), some("::Foo::Bar"));
        assert_eq!(f.resolve(&mut r, "_Bar", &context), some("::Foo::_Bar"));
        assert_eq!(f.resolve(&mut r, "baz", &context), some("::Foo::baz"));

        assert_eq!(f.resolve(&mut r, "::Bar", &context), None);
        assert_eq!(f.resolve(&mut r, "::_Bar", &context), None);
        assert_eq!(f.resolve(&mut r, "::baz", &context), None);
    }

    #[test]
    fn resolve_failure() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::Foo", "::Foo::Bar"], &[]);

        assert_eq!(
            f.resolve(&mut r, "Foo::Bar", &["::Foo", "::Foo::Foo"]),
            None
        );
    }

    #[test]
    fn duplicated_resolve() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::X", "::X::X"], &[]);

        assert_eq!(f.resolve(&mut r, "X", &["::X"]), some("::X::X"));
    }

    #[test]
    fn top_resolve() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::X", "::X::Y", "::X::Y::Z", "::X::Y::Y"], &[]);

        assert_eq!(
            f.resolve(&mut r, "Y", &["::X::Y", "::X::Y::Z"]),
            some("::X::Y::Y")
        );
        assert_eq!(f.resolve(&mut r, "Y::Z", &["::X::Y", "::X::Y::Z"]), None);
        assert_eq!(
            f.resolve(&mut r, "Y::Z", &["::X", "::X::Y::Z"]),
            some("::X::Y::Z")
        );
    }

    #[test]
    fn object_name() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &[
                "::MyObject",
                "::MyObject::name",
                "::MyObject::name2",
                "::Symbol",
                "::String",
            ],
            &[],
        );

        assert_eq!(
            f.resolve(&mut r, "name", &["::MyObject"]),
            some("::MyObject::name")
        );
        assert_eq!(
            f.resolve(&mut r, "name2", &["::MyObject"]),
            some("::MyObject::name2")
        );
    }

    #[test]
    fn resolve_namespace_returns_known_absolute_name_as_is() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::Bar"], &[]);

        assert_eq!(
            f.resolve_namespace(&mut r, "::Foo", &["::Nope"]),
            Ok("::Foo".to_owned())
        );
        assert_eq!(
            f.resolve_namespace(&mut r, "Foo::Bar", &[]),
            Ok("::Foo::Bar".to_owned())
        );
        assert_eq!(
            f.resolve_namespace(&mut r, "Missing", &[]),
            Err(Unresolved::Unknown)
        );
    }

    #[test]
    fn module_alias() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &["::MyObject", "::MyObject::name2", "::Symbol", "::foo"],
            &[("::Alias", "::MyObject", &[])],
        );

        assert_eq!(
            f.resolve(&mut r, "Alias::name2", &[]),
            some("::MyObject::name2")
        );
        assert_eq!(
            f.resolve(&mut r, "Alias::name2", &["::MyObject"]),
            some("::MyObject::name2")
        );
        assert_eq!(
            f.resolve(&mut r, "name2", &["::MyObject"]),
            some("::MyObject::name2")
        );
    }

    #[test]
    fn module_alias2() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &["::M", "::M::N", "::M::N::O", "::C"],
            &[("::M::N2", "N", &["::M"])],
        );

        assert_eq!(f.resolve(&mut r, "M::N2", &["::C"]), some("::M::N"));
        assert_eq!(f.resolve(&mut r, "M::N2::O", &["::C"]), some("::M::N::O"));
    }

    #[test]
    fn module_alias_cyclic() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &["::M"],
            &[
                ("::M::N1", "N2", &["::M"]),
                ("::M::N2", "N3", &["::M"]),
                ("::M::N3", "N1", &["::M"]),
            ],
        );

        assert_eq!(f.resolve(&mut r, "M::N1", &[]), None);
        assert_eq!(f.resolve(&mut r, "M::N2", &[]), None);
        assert_eq!(f.resolve(&mut r, "M::N3", &[]), None);
    }

    #[test]
    fn module_alias_to_out() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &["::M", "::M::M1"],
            &[("::M::N1", "M", &[]), ("::M::N2", "M", &[])],
        );

        assert_eq!(
            f.resolve(&mut r, "M::N1::N2::N1::N2::M1", &[]),
            some("::M::M1")
        );
    }

    #[test]
    fn module_alias_pocke() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::M", "::M::N", "::C"], &[("::M::N2", "N", &["::M"])]);

        assert_eq!(f.resolve(&mut r, "M::N2", &["::C"]), some("::M::N"));
    }

    #[test]
    fn module_alias_absolute() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &["::M1", "::M2", "::Aliases"],
            &[
                ("::Aliases::M1", "::M1", &["::Aliases"]),
                ("::Aliases::M2", "::M2", &["::Aliases"]),
            ],
        );

        assert_eq!(f.resolve(&mut r, "Aliases::M2", &[]), some("::M2"));
        assert_eq!(f.resolve(&mut r, "Aliases::M2", &["::M1"]), some("::M2"));
    }

    fn cyclic_resolver(f: &mut Fixture) -> TypeNameResolver {
        f.resolver(&["::M"], &[("::C", "D", &[]), ("::D", "C", &[])])
    }

    #[test]
    fn resolve_namespace_reports_cycle_and_unknown() {
        let mut f = Fixture::new();
        let mut r = cyclic_resolver(&mut f);

        assert_eq!(
            f.resolve_namespace(&mut r, "::C", &[]),
            Err(Unresolved::Cyclic)
        );
        assert_eq!(
            f.resolve_namespace(&mut r, "::Missing", &[]),
            Err(Unresolved::Unknown)
        );
    }

    #[test]
    fn resolve_caches_cycle_as_nil_for_later_resolve_namespace() {
        let mut f = Fixture::new();
        let mut r = cyclic_resolver(&mut f);

        assert_eq!(f.resolve(&mut r, "::C", &[]), None);
        assert_eq!(
            f.resolve_namespace(&mut r, "::C", &[]),
            Err(Unresolved::Unknown)
        );
    }

    #[test]
    fn resolve_namespace_does_not_cache_failures() {
        let mut f = Fixture::new();
        let mut r = cyclic_resolver(&mut f);

        assert_eq!(
            f.resolve_namespace(&mut r, "::C", &[]),
            Err(Unresolved::Cyclic)
        );
        assert_eq!(
            f.resolve_namespace(&mut r, "::C", &[]),
            Err(Unresolved::Cyclic)
        );
        assert_eq!(f.resolve(&mut r, "::C", &[]), None);
        assert_eq!(
            f.resolve_namespace(&mut r, "::C", &[]),
            Err(Unresolved::Unknown)
        );
    }

    #[test]
    #[should_panic(expected = "Context must be normalized: ::Zed")]
    fn unnormalized_context_panics() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo"], &[]);

        f.resolve(&mut r, "Bar", &["::Zed"]);
    }

    #[test]
    #[should_panic(expected = "Type name must be a class name: foo")]
    fn resolve_namespace_rejects_non_class_name() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo"], &[]);

        let _ = f.resolve_namespace(&mut r, "foo", &[]);
    }
}
