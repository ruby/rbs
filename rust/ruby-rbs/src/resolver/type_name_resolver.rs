use std::collections::HashMap;
use std::hash::BuildHasherDefault;

use crate::ids::{IdHashMap, IdHashSet, IdSliceHasher, SymbolId, TypeName, TypeNameTag};
use crate::interners::Interners;
use crate::type_name::Kind;

type Cache = HashMap<
    Box<[TypeName]>,
    IdHashMap<TypeNameTag, Option<TypeName>>,
    BuildHasherDefault<IdSliceHasher>,
>;

pub struct TypeNameResolver {
    all_names: IdHashSet<TypeNameTag>,
    cache: Cache,
}

impl TypeNameResolver {
    pub fn new(all_names: impl IntoIterator<Item = TypeName>) -> Self {
        Self {
            all_names: all_names.into_iter().collect(),
            cache: Cache::default(),
        }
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
    ) -> Option<TypeName> {
        if self.is_known_absolute(interners, name) {
            return Some(name);
        }
        assert!(
            is_class(interners, name),
            "Type name must be a class name: {}",
            display(interners, name)
        );
        if let Some(&cached) = self.cached(context, name) {
            return cached;
        }
        let namespace = self.resolve_namespace_uncached(interners, name, context)?;
        self.store(context, name, Some(namespace));
        Some(namespace)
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
            return self.resolve_namespace_uncached(interners, name, context);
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
        let namespace = self.resolve_namespace_uncached(interners, namespace, context)?;
        let resolved = names.child_id(namespace, last);
        self.all_names.contains(&resolved).then_some(resolved)
    }

    fn resolve_namespace_uncached(
        &self,
        interners: &Interners,
        name: TypeName,
        context: &[TypeName],
    ) -> Option<TypeName> {
        let names = &interners.type_names;
        let parent = names.parent(name).expect("class name has segments");
        let segment = names.last_segment(name).expect("class name has segments");

        if !names.is_root(parent) {
            let namespace = self.resolve_namespace_uncached(interners, parent, context)?;
            let child = names.child_id(namespace, segment);
            return self.all_names.contains(&child).then_some(child);
        }
        if names.is_absolute(name) {
            let candidate = names.child_id(names.absolute_root(), segment);
            return self.all_names.contains(&candidate).then_some(candidate);
        }
        self.resolve_head(interners, segment, context)
    }

    fn resolve_head(
        &self,
        interners: &Interners,
        head: SymbolId,
        context: &[TypeName],
    ) -> Option<TypeName> {
        let names = &interners.type_names;
        for &inner in context.iter().rev() {
            assert!(
                self.all_names.contains(&inner),
                "Context must be normalized: {}",
                display(interners, inner)
            );
            let candidate = names.child_id(inner, head);
            if self.all_names.contains(&candidate) {
                return Some(candidate);
            }
        }
        let candidate = names.child_id(names.absolute_root(), head);
        self.all_names.contains(&candidate).then_some(candidate)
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

        fn resolver(&mut self, names: &[&str]) -> TypeNameResolver {
            let all_names = self.names(names);
            TypeNameResolver::new(all_names)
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
        ) -> Option<String> {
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
    fn resolve() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo", "::Foo::Bar", "::Foo::Bar::Baz", "::Bar"]);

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
        let mut r = f.resolver(&["::Foo", "::Foo::Bar", "::Foo::_Bar", "::Foo::baz"]);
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
        let mut r = f.resolver(&["::Foo", "::Foo::Foo", "::Foo::Bar"]);

        assert_eq!(
            f.resolve(&mut r, "Foo::Bar", &["::Foo", "::Foo::Foo"]),
            None
        );
    }

    #[test]
    fn duplicated_resolve() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::X", "::X::X"]);

        assert_eq!(f.resolve(&mut r, "X", &["::X"]), some("::X::X"));
    }

    #[test]
    fn top_resolve() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::X", "::X::Y", "::X::Y::Z", "::X::Y::Y"]);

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
        let mut r = f.resolver(&[
            "::MyObject",
            "::MyObject::name",
            "::MyObject::name2",
            "::Symbol",
            "::String",
        ]);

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
        let mut r = f.resolver(&["::Foo", "::Foo::Bar"]);

        assert_eq!(
            f.resolve_namespace(&mut r, "::Foo", &["::Nope"]),
            some("::Foo")
        );
        assert_eq!(
            f.resolve_namespace(&mut r, "Foo::Bar", &[]),
            some("::Foo::Bar")
        );
        assert_eq!(f.resolve_namespace(&mut r, "Missing", &[]), None);
    }

    #[test]
    #[should_panic(expected = "Context must be normalized: ::Zed")]
    fn unnormalized_context_panics() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo"]);

        f.resolve(&mut r, "Bar", &["::Zed"]);
    }

    #[test]
    #[should_panic(expected = "Type name must be a class name: foo")]
    fn resolve_namespace_rejects_non_class_name() {
        let mut f = Fixture::new();
        let mut r = f.resolver(&["::Foo"]);

        let _ = f.resolve_namespace(&mut r, "foo", &[]);
    }
}
