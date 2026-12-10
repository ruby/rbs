# `TypeNameResolver#resolve` in rust-djinn

An experiment with [rust-djinn](https://github.com/shenniger/rust-djinn): the human
writes a specification that relates inputs to outputs, an LLM writes the Rust that
computes the output, and the LLM also has to hand over machine-checked proofs (Lean 4,
over the [Aeneas](https://github.com/AeneasVerif/aeneas) model of the Rust) that

* the specification admits at most one output for each input (`unambiguous`),
* the implementation returns that output, terminates and never panics (`impl_correct`),
* each `#[ensures]` follows from the specification (`ens_*`), and
* the specification never indexes out of bounds or calls a relation outside its
  precondition (`wf`).

The subject is `RBS::Resolver::TypeNameResolver#resolve`
([`lib/rbs/resolver/type_name_resolver.rb`](../../lib/rbs/resolver/type_name_resolver.rb)):
the lookup of a type name through the enclosing `module`/`class` scopes.

What came out:

| | |
|---|---|
| Specification, the input | [`src/spec.rs`](src/spec.rs): 72 lines, 4 relations and 1 function |
| Implementation, written by the agent | [`djinn/solution/mod.rs`](djinn/solution/mod.rs): 95 lines of Rust |
| Proofs, written by the agent | [`djinn/proofs/RbsResolver/Proofs.lean`](djinn/proofs/RbsResolver/Proofs.lean) and [`Proofs/`](djinn/proofs/RbsResolver/Proofs): 663 lines of Lean |
| `cargo djinn verify` | `PASS`: 8 of 8 obligations, and the axiom audit |
| The agent run (`cargo djinn implement --agent claude`) | 15 m 40 s, 117 tool calls, 4 runs of the verifier, $5.07 as Claude Code reports it |
| The same answers as `RBS::Resolver::TypeNameResolver` | on all 109,314 queries of the [differential test](#does-it-work) |

## The specification

[`src/spec.rs`](src/spec.rs) is everything a human wrote about the function. It has no
executable code. Symbols are interned, a type name is the list of its components, and
`context[0]` is the innermost scope:

```rust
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
```

How it reads next to the Ruby:

| Ruby | Specification |
|---|---|
| `resolve_head_namespace` / `resolve_type_name` walk the context from the innermost module and return the first hit | `binds`: scope `k` declares the first component, *and no scope further in does* |
| `tail.inject(head) { ... has_type_name?(type_name) ... or return nil }` | `for i in 1..name.len() + 1 { qualify(context, k, name[..i]) in all_names; }` |
| `return nil` from the fold, with no retry in an outer scope | the `None` arm: the scope that binds the head lacks a part of the name |
| `has_type_name?(inner) or raise "Context must be normalized"` | `#[requires(for c in context: c in all_names)]` |
| `if namespace.empty? then resolve_type_name(...)`, also for an absolute name | `lexical` |

The `lexical` relation is the one place where the specification had to follow the Ruby
rather than the obvious reading. `::foo` and `::_Foo` that are not declared at the root
are looked up through the context, as `foo` and `_Foo` are, because `Namespace#empty?`
is true for the root namespace too. `test_resolve_with_dependencies__absolute_name_in_context`
pins this down, and `rbs validate` accepts `def f: () -> ::foo` in `module M` with
`type M::foo = ...` and no `::foo`. A first draft of the specification said "an absolute
name is itself, if declared, or nothing", and the differential test below reported the
difference at once. `::C`, a class name, is not looked up that way.

Not modelled: class/module aliases (`module Foo = Bar`), the cache, and the tested
names of `resolve_with_dependencies`.

## What the LLM wrote

`cargo djinn implement` copies the crate into a jail, starts a coding agent in it with
the verifier as its only judge, and takes back two things: the solution and the
proofs. Nothing in either was edited by hand.

The implementation never builds `scope::name`. It compares the candidate against each
entry of `all_names` in place and returns a clone of the entry that matches:

```rust
/// Does `full` equal `ns[..p] ++ name[..n]`? (requires `p <= ns.len()`, `n <= name.len()`)
pub fn is_join(full: &[u32], ns: &[u32], p: usize, name: &[u32], n: usize) -> bool {
    if full.len() < p {
        return false;
    }
    if full.len() - p != n {
        return false;
    }
    let mut i = 0;
    while i < full.len() {
        let x = if i < p { ns[i] } else { name[i - p] };
        if full[i] != x {
            return false;
        }
        i += 1;
    }
    true
}

/// Scope by scope, innermost first, then the root: the first scope declaring `name[..1]`.
pub fn lexical_lookup(all_names: &[Vec<u32>], context: &[Vec<u32>], name: &[u32]) -> Option<Vec<u32>> {
    let mut k = 0;
    while k < context.len() {
        let ns: &[u32] = &context[k];
        match find_join(all_names, ns, ns.len(), name, 1) {
            Some(_) => return finish(all_names, ns, ns.len(), name),
            None => {}
        }
        k += 1;
    }
    match find_join(all_names, name, 0, name, 1) {
        Some(_) => finish(all_names, name, 0, name),
        None => None,
    }
}
```

That shape comes from "never panics". A version that concatenates the scope and the
name would have to prove that `context[k].len() + name.len()` fits in a `usize`, and
nothing in the precondition says so. A name too long to exist is not in `all_names`
either, and the comparison finds that out without building it.

The obligations, all generated from the specification into
[`Obligations.lean`](djinn/proofs/RbsResolver/Obligations.lean), where each theorem is
pinned by its type and takes its proof from `Proofs.lean` by name:

| Obligation | What it says here |
|---|---|
| `resolve.unambiguous` | two outputs that the specification admits for the same input are equal |
| `resolve.impl_correct` | `solution::resolve`, as Aeneas models it, returns an output the specification admits, terminates, and does not panic, for every input that meets the `requires` |
| `resolve.exists` | every such input has an output (derived from `impl_correct`) |
| `resolve.ens_0` | a resolved name is in `all_names` |
| `join.wf`, `qualify.wf`, `binds.wf`, `resolve.wf` | every slice and index in the specification is in range, and every use of a relation meets its `requires` |

The proofs first restate the specification in plain terms
([`Proofs/Basic.lean`](djinn/proofs/RbsResolver/Proofs/Basic.lean)): `join` is `++`,
`qualify` is a function, and `binds ... true` is "the first scope that declares the
head", which at most one `k` satisfies. `unambiguous` is that uniqueness.
[`Proofs/Impl.lean`](djinn/proofs/RbsResolver/Proofs/Impl.lean) has an invariant for
each of the four loops. The audit accepts only `propext`, `Classical.choice`,
`Quot.sound` and the assumption of a 64-bit target, so a `sorry` fails it.

`cargo build` is gated on all of this. After a change to the specification:

```
error: djinn func `resolve` uses `binds`, which changed since `resolve` was verified; run `cargo djinn implement`
```

## Does it work?

[`tests/resolve.rs`](tests/resolve.rs) has the cases of `test_resolve` in
`test/rbs/resolver/type_name_resolver_test.rb` and one test for each corner the
specification spells out.

[`differential.rb`](differential.rb) compares the Rust binary with
`RBS::Resolver::TypeNameResolver.new(all_names, {})` on two workloads:

* every `resolve` call that `Environment#resolve_type_names` makes for the core library
  and all of `stdlib/`, recorded by a module prepended to the resolver;
* 2,000 random environments over two class names, one alias name and one interface
  name, where shadowing, missing prefixes and undeclared absolute names are common.

```
core + stdlib: 1147 type names, 7 class/module aliases
core + stdlib: 2895 queries over 1 environment(s), 0.03s in the Rust binary
  resolved to a name: 2895, to nothing: 0
  same answer as RBS: 2895
  DIFFERENT: 0
  queries whose answer needs a class/module alias (not modelled; RBS itself answers differently with and without aliases): 0
random: 106419 queries over 2000 environment(s), 0.07s in the Rust binary
  resolved to a name: 33750, to nothing: 72669
  same answer as RBS: 106419
  DIFFERENT: 0
```

The proofs say that the Rust meets the specification. That the specification says what
RBS does is not proved by anything: this test is the evidence for it, and it is how the
`::foo` case was found.

The differential test came first. Before any proof was attempted, a throwaway
implementation stood in for the solution, to check the reading of the specification
against RBS. It was deleted before the agent started, and the agent's jail holds
`Cargo.toml`, `src/` and `djinn/` of this crate and nothing of RBS.

### The same specification without the innermost rule

To see what the `unambiguous` obligation is worth here, a copy of the crate had the
second half of `binds` removed, so that any scope that declares the head counts:

```rust
b == (qualify(context, k, name[..1]) in all_names);
```

`cargo djinn implement` on the copy ended after 37 seconds and $0.41, with no
implementation. The agent reported that the specification is ambiguous and gave a
counterexample, proved in Lean against the pinned statement of `resolve.unambiguous`
([`ambiguous/not_unambiguous.lean`](ambiguous/not_unambiguous.lean)):

```
context   = [::A]
all_names = [::A, ::A::B, ::B]
name      = B

Some(::A::B)   with k = 0
Some(::B)      with k = 1
```

It also noticed what else the change breaks: with `::A::Foo`, `::Foo` and `::Foo::Bar`
declared and `::A::Foo::Bar` not, `Foo::Bar` in `::A` now has to be `::Foo::Bar`, against
the comment "There is no second try further out".

## What did not fit

What I ran into while writing the specification, in the order I hit it:

* **The data model is the first decision, and Ruby's does not carry over.** There is no
  `Symbol`, `Set` or `Hash`: symbols are `u32`, a type name is a `Vec<u32>`, and
  `all_names` is a slice, so "is this name declared" is a scan. The implementation is
  not free to build an index, because the signature is part of the specification.
* **No array literal in a constraint.** `qualify(context, k, [head])` is rejected, so
  the head of the name is `name[..1]`.
* **A value-level `if` works for integers only.** `r == if name in all_names { Some(name) } else { None };`
  is accepted by the macro and lowered to Lean that does not elaborate (the `if` is
  ascribed `ℤ`). The statement form `if c { r == Some(name); } else { r == None; }` works.
* **`x in domain(rel)` is for unary relations.** "`None` exactly when nothing resolves"
  would have been `(..) not in domain(lookup)`; with four inputs the `None` arm states
  it by hand.
* **The smoke test does not reach this specification.** `cargo djinn smoke-test` runs
  bounded Z3 checks while you type and reports ambiguity with a counterexample, which
  is the most attractive part of the tooling. Sequences of sequences and
  `Option<Vec<_>>` are unsupported, so here an ambiguous or contradictory specification
  shows up only when the proof fails.
* **No run-time check of the precondition.** `djinn!` normally emits `resolve_checked`,
  which evaluates the `requires` before the call. Membership in a list of lists is not
  among the preconditions it can execute, so [`src/driver.rs`](src/driver.rs) checks
  "context must be normalized" itself.
* **Class/module aliases are the hard part and are not here.** `normalize_namespace`
  recurses through alias definitions with a `visited` set. A recursive `rel` needs a
  `#[decreases]` measure, and a cyclic alias has none; the route would be a fuel
  argument bounded by the number of aliases.

## Reproducing

`cargo build` and the tests need only Rust: the `djinn!` macro compiles a `fn` when
`djinn/report.toml` says it is verified and the fingerprints of the specification, the
solution and the proofs still match.

```bash
cd experiments/djinn-type-name-resolver
cargo test
cargo build --release
cd ../.. && bundle exec ruby experiments/djinn-type-name-resolver/differential.rb
```

Checking the proofs again needs the verification toolchain of
[rust-djinn's `docs/INSTALL.md`](https://github.com/shenniger/rust-djinn/blob/20c9dc28987b417e3711745029e1ad2be6a78ade/docs/INSTALL.md):
`cargo-djinn`, Charon, the Aeneas fork, Lean 4 with Mathlib, and Z3.
`djinn/proofs/lakefile.lean` and `lake-manifest.json` name the Aeneas Lean library by
the absolute path it had on the machine that ran the verification. Point them at
yours; both files are part of the fingerprint in `djinn/report.toml`, so `cargo build`
then asks for the `cargo djinn verify` below.

```bash
export DJINN_CHARON=<rust-djinn>/tools/aeneas/charon/bin/charon
export DJINN_AENEAS=<rust-djinn>/tools/aeneas/bin/aeneas
export DJINN_AENEAS_LEAN=<rust-djinn>/tools/aeneas/backends/lean
cargo djinn verify       # cargo build, Charon, Aeneas, lake build, axiom audit
cargo djinn status
```

Versions: rust-djinn `20c9dc2`, `shenniger/aeneas` `16f463e6`, Charon `de8736f7`, Lean
`v4.35.0`. With `nix` on the `PATH`, `make setup-charon` builds Charon through a flake;
without network access to the flake inputs, `cargo build --release` in `charon/charon`
and `dune build` in `charon` do the same.
