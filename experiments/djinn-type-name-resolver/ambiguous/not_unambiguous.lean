/-  Not part of the Lean project in `djinn/proofs`: this file is checked against the
    `Spec.lean` of a copy of the crate in which `binds` lost its second half,

        b == (qualify(context, k, name[..1]) in all_names);

    so that any scope declaring the head of the name counts, not only the innermost.
    `cargo djinn implement` on that copy stopped with this proof that the pinned
    statement of `resolve.unambiguous` is false. See the README. -/
import Aeneas
import RbsResolver.Spec

open Aeneas Std Result
open RbsResolver.Spec
open scoped Classical

-- context = [[1]], all_names = [[1], [1,2], [2]], relative name [2], is_class = true
def ctx : List (List U32) := [[1#u32]]
def names : List (List U32) := [[1#u32], [1#u32, 2#u32], [2#u32]]

theorem lex : lexical_spec names false true [2#u32] true := by
  simp [lexical_spec, lexical_pre]

theorem inner : resolve_spec names ctx false true [2#u32] (some [1#u32, 2#u32]) := by
  refine ⟨⟨by simp, by simp [ctx, names]⟩, fun _ => ?_, fun h => absurd lex h⟩
  refine ⟨0, by simp, by simp [ctx], ?_, ?_, ?_⟩
  · refine ⟨⟨by simp [ctx], by simp⟩, ?_⟩
    refine ⟨fun _ => ?_, fun _ => rfl⟩
    exact ⟨[1#u32, 2#u32], ⟨by simp [qualify_pre, ctx], fun _ => by simp [join_spec, join_pre, ctx], by simp [ctx]⟩, by simp [names]⟩
  · intro i h1 h2
    have : i = 1 := by simp at h2; omega
    subst this
    exact ⟨[1#u32, 2#u32], ⟨by simp [qualify_pre, ctx], fun _ => by simp [join_spec, join_pre, ctx], by simp [ctx]⟩, by simp [names]⟩
  · exact ⟨by simp [qualify_pre, ctx], fun _ => by simp [join_spec, join_pre, ctx], by simp [ctx]⟩

theorem outer : resolve_spec names ctx false true [2#u32] (some [2#u32]) := by
  refine ⟨⟨by simp, by simp [ctx, names]⟩, fun _ => ?_, fun h => absurd lex h⟩
  refine ⟨1, by simp, by simp [ctx], ?_, ?_, ?_⟩
  · refine ⟨⟨by simp [ctx], by simp⟩, ?_⟩
    refine ⟨fun _ => ?_, fun _ => rfl⟩
    exact ⟨[2#u32], ⟨by simp [qualify_pre, ctx], by simp [ctx], fun _ => rfl⟩, by simp [names]⟩
  · intro i h1 h2
    have : i = 1 := by simp at h2; omega
    subst this
    exact ⟨[2#u32], ⟨by simp [qualify_pre, ctx], by simp [ctx], fun _ => rfl⟩, by simp [names]⟩
  · exact ⟨by simp [qualify_pre, ctx], by simp [ctx], fun _ => rfl⟩

theorem not_unambiguous :
    ¬ ∀ (all_names : List (List U32)) (context : List (List U32)) (absolute : Bool) (is_class : Bool) («name» : List U32) («o₁» : Option (List U32)) («o₂» : Option (List U32)),
      resolve_spec all_names context absolute is_class «name» «o₁» → resolve_spec all_names context absolute is_class «name» «o₂» → o₁ = o₂ := by
  intro h
  have := h _ _ _ _ _ _ _ inner outer
  simp at this

#print axioms not_unambiguous
