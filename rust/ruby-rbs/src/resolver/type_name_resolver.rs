use std::borrow::Cow;
use std::collections::HashMap;
use std::hash::BuildHasherDefault;

use super::Dependency;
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

type CacheEntry = (Option<TypeName>, Box<[Dependency]>);
type Cache =
    HashMap<Box<[TypeName]>, IdHashMap<TypeNameTag, CacheEntry>, BuildHasherDefault<IdSliceHasher>>;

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
        self.resolve_cached(interners, name, context).0
    }

    #[must_use]
    pub fn resolve_with_dependencies(
        &mut self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
    ) -> (Option<TypeName>, Cow<'_, [Dependency]>) {
        if self.is_known_absolute(interners, name) {
            let dependency = Dependency::from_name(interners, name);
            return (Some(name), Cow::Owned(vec![dependency]));
        }
        let (resolved, tried) = self.resolve_cached(interners, name, context);
        (*resolved, Cow::Borrowed(tried))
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
        if let Some(&(cached, _)) = self.cached(context, name) {
            return cached.ok_or(Unresolved::Unknown);
        }
        let mut tried = initial_dependencies(interners, name);
        let namespace = self.resolve_namespace_uncached(
            interners,
            name,
            context,
            &mut IdHashSet::default(),
            &mut tried,
        )?;
        self.store(context, name, (Some(namespace), tried.into()));
        Ok(namespace)
    }

    fn is_known_absolute(&self, interners: &Interners, name: TypeName) -> bool {
        interners.type_names.is_absolute(name) && self.all_names.contains(&name)
    }

    fn resolve_cached(
        &mut self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
    ) -> &CacheEntry {
        if self.cached(context, name).is_none() {
            let mut tried = initial_dependencies(interners, name);
            let resolved = self.resolve_uncached(interners, name, context, &mut tried);
            self.store(context, name, (resolved, tried.into()));
        }
        &self.cache[context][&name]
    }

    fn cached(&self, context: &[TypeName], name: TypeName) -> Option<&CacheEntry> {
        self.cache.get(context)?.get(&name)
    }

    fn store(&mut self, context: &[TypeName], name: TypeName, entry: CacheEntry) {
        if let Some(inner) = self.cache.get_mut(context) {
            inner.insert(name, entry);
            return;
        }
        let mut inner = IdHashMap::default();
        inner.insert(name, entry);
        self.cache.insert(context.into(), inner);
    }

    fn resolve_uncached(
        &self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
        tried: &mut Vec<Dependency>,
    ) -> Option<TypeName> {
        if is_class(interners, name) {
            return self
                .resolve_namespace_uncached(
                    interners,
                    name,
                    context,
                    &mut IdHashSet::default(),
                    tried,
                )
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
            return self.resolve_head(interners, last, context, tried);
        }
        let namespace = self
            .resolve_namespace_uncached(
                interners,
                namespace,
                context,
                &mut IdHashSet::default(),
                tried,
            )
            .ok()?;
        self.has_type_name(
            interners,
            Dependency {
                parent: namespace,
                segment: last,
            },
            tried,
        )
    }

    fn resolve_namespace_uncached(
        &self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
        visited: &mut IdHashSet<TypeNameTag>,
        tried: &mut Vec<Dependency>,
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
            self.has_namespace(
                interners,
                Dependency {
                    parent: names.absolute_root(),
                    segment: head,
                },
                tried,
            )
        } else {
            self.resolve_head_namespace(interners, head, context, tried)
        };
        let mut namespace = head.ok_or(Unresolved::Unknown)?;
        if let Some(target) = self.aliases.get(&namespace) {
            namespace = self.normalize_namespace(interners, namespace, target, visited, tried)?;
        }

        for segment in tail.into_iter().rev() {
            let dependency = Dependency {
                parent: namespace,
                segment,
            };
            let child = dependency.type_name(interners);
            namespace = if self.has_type_name(interners, dependency, tried).is_some() {
                child
            } else if let Some(target) = self.aliases.get(&child) {
                self.normalize_namespace(interners, child, target, visited, tried)?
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
        tried: &mut Vec<Dependency>,
    ) -> Result<TypeName, Unresolved> {
        if !visited.insert(alias) {
            return Err(Unresolved::Cyclic);
        }
        let resolved = self.resolve_namespace_uncached(
            interners,
            target.name,
            &target.context,
            visited,
            tried,
        );
        visited.remove(&alias);
        resolved
    }

    fn resolve_head(
        &self,
        interners: &Interners,
        head: SymbolId,
        context: &[TypeName],
        tried: &mut Vec<Dependency>,
    ) -> Option<TypeName> {
        self.find_in_context(interners, head, context, tried, |candidate, tried| {
            self.has_type_name(interners, candidate, tried)
        })
    }

    fn resolve_head_namespace(
        &self,
        interners: &Interners,
        head: SymbolId,
        context: &[TypeName],
        tried: &mut Vec<Dependency>,
    ) -> Option<TypeName> {
        self.find_in_context(interners, head, context, tried, |candidate, tried| {
            self.has_namespace(interners, candidate, tried)
        })
    }

    fn find_in_context(
        &self,
        interners: &Interners,
        head: SymbolId,
        context: &[TypeName],
        tried: &mut Vec<Dependency>,
        find: impl Fn(Dependency, &mut Vec<Dependency>) -> Option<TypeName>,
    ) -> Option<TypeName> {
        for &inner in context.iter().rev() {
            assert!(
                self.has_type_name(interners, Dependency::from_name(interners, inner), tried)
                    .is_some(),
                "Context must be normalized: {}",
                display(interners, inner)
            );
            let candidate = Dependency {
                parent: inner,
                segment: head,
            };
            if let Some(found) = find(candidate, tried) {
                return Some(found);
            }
        }
        let root = interners.type_names.absolute_root();
        find(
            Dependency {
                parent: root,
                segment: head,
            },
            tried,
        )
    }

    fn has_type_name(
        &self,
        interners: &Interners,
        candidate: Dependency,
        tried: &mut Vec<Dependency>,
    ) -> Option<TypeName> {
        tried.push(candidate);
        let name = candidate.type_name(interners);
        self.all_names.contains(&name).then_some(name)
    }

    fn has_namespace(
        &self,
        interners: &Interners,
        candidate: Dependency,
        tried: &mut Vec<Dependency>,
    ) -> Option<TypeName> {
        self.has_type_name(interners, candidate, tried).or_else(|| {
            tried.push(candidate);
            let name = candidate.type_name(interners);
            self.aliases.contains_key(&name).then_some(name)
        })
    }
}

fn initial_dependencies(interners: &Interners, name: TypeName) -> Vec<Dependency> {
    if interners.type_names.is_absolute(name) {
        vec![Dependency::from_name(interners, name)]
    } else {
        Vec::new()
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

    fn dependency_names(interners: &Interners, tried: &[Dependency]) -> Vec<String> {
        tried.iter().map(|d| d.display(interners)).collect()
    }

    #[test]
    fn relative_dependencies_follow_context_lookup_order() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::Bar", "::Bar", "::Baz"], &[]);
        let context = f.names(&["::Foo"]);
        for (query, expected, dependencies) in [
            ("Bar", Some("::Foo::Bar"), &["::Foo", "::Foo::Bar"][..]),
            (
                "Baz",
                Some("::Baz"),
                &["::Foo", "::Foo::Baz", "::Foo::Baz", "::Baz"],
            ),
            (
                "Qux",
                None,
                &["::Foo", "::Foo::Qux", "::Foo::Qux", "::Qux", "::Qux"],
            ),
            (
                "Bar::Qux",
                None,
                &["::Foo", "::Foo::Bar", "::Foo::Bar::Qux"],
            ),
        ] {
            let name = f.name(query);
            let (result, tried) = r.resolve_with_dependencies(&f.interners, name, &context);
            assert_eq!(result, expected.map(|n| f.name(n)), "{query}");
            assert_eq!(
                dependency_names(&f.interners, &tried),
                dependencies,
                "{query}"
            );
        }
    }

    #[test]
    fn absolute_dependencies_start_with_the_query_and_ignore_context() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::_Bar", "::Foo::baz", "::Bar"], &[]);
        let context = f.names(&["::Foo"]);
        for (query, expected, dependencies) in [
            ("::Bar", Some("::Bar"), &["::Bar"][..]),
            ("::_Bar", None, &["::_Bar"]),
            ("::baz", None, &["::baz"]),
            ("::Qux", None, &["::Qux", "::Qux", "::Qux"]),
            ("::Qux::Bar", None, &["::Qux::Bar", "::Qux", "::Qux"]),
        ] {
            let name = f.name(query);
            let (result, tried) = r.resolve_with_dependencies(&f.interners, name, &context);
            assert_eq!(result, expected.map(|n| f.name(n)), "{query}");
            assert_eq!(
                dependency_names(&f.interners, &tried),
                dependencies,
                "{query}"
            );
        }
    }

    #[test]
    fn namespace_resolution_preserves_nested_absolute_dependencies() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::Bar"], &[("::Baz", "::Foo", &[])]);
        let name = f.name("::Baz::Bar");
        let bar = f.name("::Foo::Bar");
        assert_eq!(r.resolve_namespace(&f.interners, name, &[]), Ok(bar));
        let (result, tried) = r.resolve_with_dependencies(&f.interners, name, &[]);
        assert_eq!(result, Some(bar));
        assert_eq!(
            dependency_names(&f.interners, &tried),
            ["::Baz::Bar", "::Baz", "::Baz", "::Foo", "::Foo::Bar"]
        );
    }

    #[test]
    fn equal_contexts_preserve_dependencies_after_resolve() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Bar"], &[]);
        let context = f.names(&["::Foo"]);
        let bar = f.name("Bar");
        let expected = Some(f.name("::Bar"));
        assert_eq!(r.resolve(&f.interners, bar, &context), expected);

        for context in [context, f.names(&["::Foo"])] {
            let (result, tried) = r.resolve_with_dependencies(&f.interners, bar, &context);
            assert_eq!(result, expected);
            assert_eq!(
                dependency_names(&f.interners, &tried),
                ["::Foo", "::Foo::Bar", "::Foo::Bar", "::Bar"]
            );
        }
    }

    #[test]
    fn dependencies_follow_the_alias_target_context() {
        let mut f = Fixture::new();
        let mut r = f.resolver(
            &["::Foo", "::Bar", "::Bar::Baz"],
            &[("::Foo::MyBar", "Bar", &["::Foo"])],
        );
        let name = f.name("Foo::MyBar::Baz");
        let (result, tried) = r.resolve_with_dependencies(&f.interners, name, &[]);
        assert_eq!(result, Some(f.name("::Bar::Baz")));
        assert_eq!(
            dependency_names(&f.interners, &tried),
            [
                "::Foo",
                "::Foo::MyBar",
                "::Foo",
                "::Foo::Bar",
                "::Foo::Bar",
                "::Bar",
                "::Bar::Baz"
            ]
        );
    }

    #[test]
    fn dependencies_include_failed_alias_target_lookups() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo"], &[("::Foo::MyBar", "Bar", &["::Foo"])]);
        let name = f.name("Foo::MyBar");
        let (result, tried) = r.resolve_with_dependencies(&f.interners, name, &[]);
        assert_eq!(result, None);
        assert_eq!(
            dependency_names(&f.interners, &tried),
            [
                "::Foo",
                "::Foo::MyBar",
                "::Foo",
                "::Foo::Bar",
                "::Foo::Bar",
                "::Bar",
                "::Bar"
            ]
        );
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
