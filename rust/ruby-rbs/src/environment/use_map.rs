use crate::ast::{Directive, UseClause};
use crate::ids::{IdHashMap, SymbolTag, TypeName, TypeNameTag};
use crate::type_name::TypeNameInterner;

pub struct UseMapTable {
    children: IdHashMap<TypeNameTag, Vec<TypeName>>,
}

impl UseMapTable {
    pub fn new(names: &TypeNameInterner, known_types: impl IntoIterator<Item = TypeName>) -> Self {
        let mut children = IdHashMap::<TypeNameTag, Vec<TypeName>>::default();
        for name in known_types {
            if let Some(parent) = names.parent(name)
                && !names.is_root(parent)
            {
                children.entry(parent).or_default().push(name);
            }
        }
        Self { children }
    }
}

pub struct UseMap {
    imports: IdHashMap<SymbolTag, TypeName>,
}

impl UseMap {
    pub fn build(
        names: &mut TypeNameInterner,
        table: &UseMapTable,
        directives: &[Directive],
    ) -> Self {
        let mut imports = IdHashMap::default();
        for directive in directives {
            let Directive::Use(directive) = directive else {
                continue;
            };
            for clause in &directive.clauses {
                match clause {
                    UseClause::Single(single) => {
                        let target = names.to_absolute(single.type_name);
                        let key = single
                            .new_name
                            .unwrap_or_else(|| names.last_segment(target).unwrap());
                        imports.insert(key, target);
                    }
                    UseClause::Wildcard(wildcard) => {
                        let namespace = names.to_absolute(wildcard.namespace);
                        if let Some(children) = table.children.get(&namespace) {
                            for &child in children {
                                imports.insert(names.last_segment(child).unwrap(), child);
                            }
                        }
                    }
                }
            }
        }
        Self { imports }
    }

    pub fn try_resolve(&self, names: &mut TypeNameInterner, name: TypeName) -> Option<TypeName> {
        if self.imports.is_empty() || names.is_absolute(name) {
            return None;
        }
        if names.is_root(names.parent(name)?) {
            return self.imports.get(&names.last_segment(name)?).copied();
        }
        let segments = names.segments(name);
        let (head, tail) = segments.split_first()?;
        let target = *self.imports.get(head)?;
        Some(names.extend(target, tail.iter().copied()))
    }

    pub fn resolve(&self, names: &mut TypeNameInterner, name: TypeName) -> TypeName {
        self.try_resolve(names, name).unwrap_or(name)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ast::{AstConverter, ResolveTypeNamesDirective};
    use crate::interners::Interners;
    use crate::node::parse;

    struct Fixture {
        interners: Interners,
        map: UseMap,
    }

    impl Fixture {
        fn new(source: &str) -> Self {
            Self::with_leading_directives([], source)
        }

        fn with_leading_directives(
            leading: impl IntoIterator<Item = Directive>,
            source: &str,
        ) -> Self {
            let mut interners = Interners::new();
            let names = &mut interners.type_names;
            let strings = &mut interners.strings;
            let known = [
                "::Foo",
                "::Foo::M",
                "::Foo::_I",
                "::Foo::a",
                "::Foo::N::Deep",
            ]
            .map(|s| names.parse(strings, s));
            let table = UseMapTable::new(names, known);
            let signature = parse(source).unwrap();
            let mut converter = AstConverter::new(strings, names);
            let parsed = signature.directives();
            let directives: Vec<_> = leading
                .into_iter()
                .chain(parsed.iter().map(|node| converter.convert_directive(&node)))
                .collect();
            let map = UseMap::build(names, &table, &directives);
            Self { interners, map }
        }

        fn assert_resolves(&mut self, source: &str, expected: Option<&str>) {
            let names = &mut self.interners.type_names;
            let strings = &mut self.interners.strings;
            let name = names.parse(strings, source);
            let result = self.map.try_resolve(names, name);
            assert_eq!(
                result.map(|id| names.display(id, strings)).as_deref(),
                expected,
                "{source}"
            );
            let resolved = self.map.resolve(names, name);
            assert_eq!(names.display(resolved, strings), expected.unwrap_or(source));
        }
    }

    #[test]
    fn imports_single_names_and_renames_interfaces_and_type_aliases() {
        let mut f = Fixture::new("use Foo::M, Foo::_I as _FooI, Foo::a as af\n");
        f.assert_resolves("M", Some("::Foo::M"));
        f.assert_resolves("_FooI", Some("::Foo::_I"));
        f.assert_resolves("af", Some("::Foo::a"));
        for name in ["::M", "::_FooI", "::af", "_I", "a", "Other::M"] {
            f.assert_resolves(name, None);
        }
    }

    #[test]
    fn wildcard_imports_only_direct_children() {
        let mut f = Fixture::new("use Foo::*\n");
        f.assert_resolves("M", Some("::Foo::M"));
        f.assert_resolves("_I", Some("::Foo::_I"));
        f.assert_resolves("a", Some("::Foo::a"));
        f.assert_resolves("Deep", None);
        f.assert_resolves("N", None);
    }

    #[test]
    fn wildcard_imports_nothing_from_empty_or_unknown_namespaces() {
        let mut f = Fixture::new("use Foo::M::*, Bar::*\n");
        f.assert_resolves("M", None);
    }

    #[test]
    fn replaces_only_the_head_and_interns_the_full_path() {
        let mut f = Fixture::new("use Foo as Bar\n");
        f.assert_resolves("Bar::M", Some("::Foo::M"));
        f.assert_resolves("Bar::_I", Some("::Foo::_I"));
        f.assert_resolves("Bar::a", Some("::Foo::a"));
        f.assert_resolves("Bar::Bar::Unknown", Some("::Foo::Bar::Unknown"));
        f.assert_resolves("::Bar::M", None);
    }

    #[test]
    fn replaces_the_head_with_the_full_path_of_a_nested_import() {
        let mut f = Fixture::new("use Foo::M as X\n");
        f.assert_resolves("X::Y", Some("::Foo::M::Y"));
    }

    #[test]
    fn imports_use_directives_following_a_resolve_type_names_directive() {
        let resolve_type_names = Directive::ResolveTypeNames(ResolveTypeNamesDirective {
            value: false,
            location: None,
        });
        let mut f = Fixture::with_leading_directives([resolve_type_names], "use Foo::M\n");
        f.assert_resolves("M", Some("::Foo::M"));
    }

    #[test]
    fn later_imports_override_earlier_imports() {
        let mut f = Fixture::new("use Other::M, Foo::*\nuse ::Other::a\n");
        f.assert_resolves("M", Some("::Foo::M"));
        f.assert_resolves("a", Some("::Other::a"));
    }
}
