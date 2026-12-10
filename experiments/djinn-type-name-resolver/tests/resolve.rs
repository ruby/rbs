//! The cases of `test_resolve` in `test/rbs/resolver/type_name_resolver_test.rb`, and
//! the corners the specification spells out. Symbols are written as strings here and
//! interned by position in `SYMBOLS`.

use rbs_djinn_resolver::driver::query;

const SYMBOLS: &[&str] = &["Foo", "Bar", "Baz", "Qux", "foo", "_Foo"];

/// `"::Foo::Bar"` or `"Foo::Bar"` as (absolute, is_class, components).
fn name(s: &str) -> (bool, bool, Vec<u32>) {
    let (absolute, rest) = match s.strip_prefix("::") {
        Some(rest) => (true, rest),
        None => (false, s),
    };
    let path: Vec<u32> = rest.split("::").map(|c| SYMBOLS.iter().position(|x| *x == c).unwrap_or_else(|| panic!("unknown symbol {c}")) as u32).collect();
    let is_class = rest.rsplit("::").next().unwrap().starts_with(|c: char| c.is_ascii_uppercase());
    (absolute, is_class, path)
}

fn names(list: &[&str]) -> Vec<Vec<u32>> {
    list.iter().map(|s| name(s).2).collect()
}

/// `context` is written innermost first.
fn resolve(all_names: &[&str], context: &[&str], type_name: &str) -> Option<String> {
    let (absolute, is_class, path) = name(type_name);
    let full = query(&names(all_names), &names(context), absolute, is_class, &path).expect("precondition");
    full.map(|p| p.iter().map(|&s| format!("::{}", SYMBOLS[s as usize])).collect())
}

fn some(s: &str) -> Option<String> {
    Some(s.to_string())
}

const ENV: &[&str] = &["::Foo", "::Foo::Bar", "::Foo::Bar::Baz", "::Bar"];

#[test]
fn rbs_test_resolve() {
    assert_eq!(resolve(ENV, &[], "::Foo"), some("::Foo"));
    assert_eq!(resolve(ENV, &[], "Foo"), some("::Foo"));
    assert_eq!(resolve(ENV, &[], "Bar"), some("::Bar"));
    assert_eq!(resolve(ENV, &[], "Baz"), None);

    assert_eq!(resolve(ENV, &["::Foo"], "Foo"), some("::Foo"));
    assert_eq!(resolve(ENV, &["::Foo"], "Bar"), some("::Foo::Bar"));
    assert_eq!(resolve(ENV, &["::Foo"], "Bar::Baz"), some("::Foo::Bar::Baz"));

    assert_eq!(resolve(ENV, &["::Foo::Bar::Baz"], "Bar"), some("::Bar"));
}

#[test]
fn the_innermost_scope_wins() {
    assert_eq!(resolve(ENV, &["::Foo", "::Bar"], "Bar"), some("::Foo::Bar"));
    assert_eq!(resolve(ENV, &["::Bar", "::Foo"], "Bar"), some("::Foo::Bar"));
}

#[test]
fn no_second_try_further_out() {
    // `Bar` is bound by `::Foo`, where `::Foo::Bar::Qux` is missing. `::Bar::Qux` is not tried.
    let env = &["::Foo", "::Foo::Bar", "::Bar", "::Bar::Qux"];
    assert_eq!(resolve(env, &["::Foo"], "Bar::Qux"), None);
    assert_eq!(resolve(env, &[], "Bar::Qux"), some("::Bar::Qux"));
}

#[test]
fn a_scope_is_not_its_prefixes() {
    // In `module Foo; class Bar::Baz`, the scopes are `::Foo::Bar::Baz` and `::Foo`: not `::Foo::Bar`.
    let env = &["::Foo", "::Foo::Bar", "::Foo::Bar::Baz", "::Foo::Bar::Qux", "::Qux"];
    assert_eq!(resolve(env, &["::Foo::Bar::Baz", "::Foo"], "Qux"), some("::Qux"));
    assert_eq!(resolve(env, &["::Foo::Bar::Baz", "::Foo::Bar", "::Foo"], "Qux"), some("::Foo::Bar::Qux"));
}

#[test]
fn every_part_of_the_name_must_be_declared() {
    // `::Foo::Bar::Baz` is declared, `::Foo::Bar` is not.
    let env = &["::Foo", "::Foo::Bar::Baz"];
    assert_eq!(resolve(env, &[], "Foo::Bar::Baz"), None);
    assert_eq!(resolve(env, &[], "::Foo::Bar::Baz"), some("::Foo::Bar::Baz"));
}

#[test]
fn an_undeclared_absolute_name() {
    let env = &["::Foo", "::Foo::foo", "::Foo::_Foo", "::Foo::Bar"];
    // A class name is itself or nothing.
    assert_eq!(resolve(env, &["::Foo"], "::Bar"), None);
    // An alias or interface name directly under the root is looked up in the context.
    assert_eq!(resolve(env, &["::Foo"], "::foo"), some("::Foo::foo"));
    assert_eq!(resolve(env, &["::Foo"], "::_Foo"), some("::Foo::_Foo"));
    assert_eq!(resolve(env, &[], "::foo"), None);
}

#[test]
fn the_context_must_be_declared() {
    let (absolute, is_class, path) = name("Foo");
    assert!(query(&names(ENV), &names(&["::Qux"]), absolute, is_class, &path).is_err());
}
