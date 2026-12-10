//! `RBS::Resolver::TypeNameResolver#resolve` as a specification.
//!
//! Symbols are interned, and a type name is the list of its components: `::Foo::Bar`
//! is `[Foo, Bar]`, and the root namespace is `[]`. Every name in `all_names` and in
//! `context` is absolute. `is_class` says that the name is a class name (`Foo::Bar`),
//! not an alias name (`Foo::bar`) or an interface name (`Foo::_Bar`).
//!
//! Class/module aliases (`module Foo = Bar`) are not modelled.

use djinn::djinn;

djinn! {
    // The type name `ns::name`.
    pub rel join(ns: &[u32], name: &[u32]) -> full: Vec<u32> {
        full.len() == ns.len() + name.len();
        full[..ns.len()] == ns;
        full[ns.len()..] == name;
    }

    // `name`, read as a member of the k-th enclosing scope. `context[0]` is the
    // innermost `module`/`class`, and past the outermost one is the root namespace.
    #[requires(0 <= k <= context.len())]
    pub rel qualify(context: &[Vec<u32>], k: int, name: &[u32]) -> full: Vec<u32> {
        if k < context.len() { full == join(context[k], name); } else { full == name; }
    }

    // The lookup of a relative name stops at scope `k`: that scope declares the
    // first component of the name, and no scope further in does.
    #[requires(0 <= k <= context.len() && name.len() >= 1)]
    pub rel binds(all_names: &[Vec<u32>], context: &[Vec<u32>], k: int, name: &[u32]) -> b: bool {
        b == (qualify(context, k, name[..1]) in all_names
              && for j in 0..k: qualify(context, j, name[..1]) not in all_names);
    }

    // Is `name` looked up through the enclosing scopes? A relative name is. So is an
    // undeclared `::foo` or `::_Foo` (absolute, no namespace, not a class name): RBS
    // resolves it in the context, as it does `foo`.
    pub rel lexical(all_names: &[Vec<u32>], absolute: bool, is_class: bool, name: &[u32]) -> b: bool {
        b == (!absolute || (name.len() == 1 && !is_class && name not in all_names));
    }

    // The absolute type name that `name` means inside `context`, if it means one.
    #[requires(name.len() >= 1)]
    #[requires(for c in context: c in all_names)]      // "Context must be normalized"
    #[ensures(r.is_some() => r.unwrap() in all_names)] // a name never resolves to an undeclared one
    pub fn resolve(all_names: &[Vec<u32>], context: &[Vec<u32>], absolute: bool, is_class: bool, name: &[u32]) -> r: Option<Vec<u32>> {
        if lexical(all_names, absolute, is_class, name) {
            match r {
                // `Foo::Bar::Baz` is `S::Foo::Bar::Baz` for the scope `S` that binds `Foo`,
                // and `S::Foo`, `S::Foo::Bar`, `S::Foo::Bar::Baz` are all declared.
                Some(full) => {
                    exists k in 0..context.len() + 1 {
                        binds(all_names, context, k, name);
                        for i in 1..name.len() + 1 { qualify(context, k, name[..i]) in all_names; }
                        qualify(context, k, name) == full;
                    }
                }
                // No scope binds `Foo`, or the one that does lacks a part of the name.
                // There is no second try further out.
                None => {
                    for k in 0..context.len() + 1 {
                        binds(all_names, context, k, name) =>
                            exists i in 1..name.len() + 1: qualify(context, k, name[..i]) not in all_names;
                    }
                }
            }
        } else {
            // `::Foo::Bar` is itself, when it is declared.
            if name in all_names { r == Some(name); } else { r == None; }
        }
    }
}
