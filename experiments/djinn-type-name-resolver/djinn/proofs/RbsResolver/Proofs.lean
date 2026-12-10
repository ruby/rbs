/-  Proofs.lean — the implementer's file. Written once by `cargo djinn
    translate`, never overwritten. Replace every `sorry`; add any helper
    lemmas you need (loop invariants, bridging lemmas) in this file. -/
import Aeneas
import RbsResolver.Spec
import RbsResolver.Vocab
import RbsResolver.Code.Funs
import RbsResolver.Proofs.Basic
import RbsResolver.Proofs.Impl

open Aeneas Std Result
open RbsResolver.Spec
open Djinn.Vocab
-- as in Spec: `decide P` on a relation takes the classical instance
open scoped Classical

set_option maxHeartbeats 1000000

namespace RbsResolver.Proofs

/-! ## join -/

theorem join.wf :
    ∀ (ns : List U32) («name» : List U32) (full : List U32), join_spec ns «name» full →
      ((0 ≤ 0 ∧ 0 ≤ (ns.length : ℤ) ∧ (ns.length : ℤ) ≤ (full.length : ℤ))) ∧
      ((0 ≤ (ns.length : ℤ) ∧ (ns.length : ℤ) ≤ (full.length : ℤ) ∧ (full.length : ℤ) ≤ (full.length : ℤ))) := by
  intro ns nm full h
  rw [join_iff] at h
  subst h
  simp only [List.length_append]
  omega

/-! ## qualify -/

theorem qualify.wf :
    ∀ (context : List (List U32)) (k : ℤ) («name» : List U32) (full : List U32), qualify_spec context k «name» full →
      k < (context.length : ℤ) → (0 ≤ k ∧ k < (context.length : ℤ)) := by
  intro C k nm full h hk
  exact ⟨h.1.1, hk⟩

/-! ## binds -/

theorem binds.wf :
    ∀ (all_names : List (List U32)) (context : List (List U32)) (k : ℤ) («name» : List U32) (b : Bool), binds_spec all_names context k «name» b →
      ((0 ≤ 0 ∧ 0 ≤ 1 ∧ 1 ≤ («name».length : ℤ)) ∧ (qualify_pre context k ((«name».drop 0).take 1))) ∧
      ((∃ v_call0 : List U32, qualify_spec context k ((«name».drop 0).take 1) v_call0 ∧ v_call0 ∈ all_names) → ∀ j : ℤ, 0 ≤ j ∧ j < k → (0 ≤ 0 ∧ 0 ≤ 1 ∧ 1 ≤ («name».length : ℤ)) ∧ (qualify_pre context j ((«name».drop 0).take 1))) := by
  intro A C k nm b h
  obtain ⟨⟨hk, hl⟩, -⟩ := h
  simp only [qualify_pre]
  exact ⟨⟨⟨by omega, by omega, by omega⟩, by omega, by omega⟩,
    fun _ j hj => ⟨⟨by omega, by omega, by omega⟩, by omega, by omega⟩⟩

/-! ## lexical -/

/-! ## resolve -/

theorem resolve.unambiguous :
    ∀ (all_names : List (List U32)) (context : List (List U32)) (absolute : Bool) (is_class : Bool) («name» : List U32) («o₁» : Option (List U32)) («o₂» : Option (List U32)),
      resolve_spec all_names context absolute is_class «name» «o₁» → resolve_spec all_names context absolute is_class «name» «o₂» → o₁ = o₂ := by
  intro A C abs cls nm o1 o2 h1 h2
  have hp := h1.1
  rw [resolve_spec_iff hp] at h1 h2
  by_cases hlex : lexical_spec A abs cls nm true
  · exact LexPost_unique (h1.1 hlex) (h2.1 hlex)
  · by_cases hm : nm ∈ A
    · rw [(h1.2 hlex).1 hm, (h2.2 hlex).1 hm]
    · rw [(h1.2 hlex).2 hm, (h2.2 hlex).2 hm]

theorem resolve.ens_0 :
    ∀ (all_names : List (List U32)) (context : List (List U32)) (absolute : Bool) (is_class : Bool) («name» : List U32) (r : Option (List U32)),
      resolve_spec all_names context absolute is_class «name» r → (r.isSome = true → r.get! ∈ all_names) := by
  intro A C abs cls nm r h hs
  have hp := h.1
  have hl : 1 ≤ nm.length := by have := hp.1; omega
  rw [resolve_spec_iff hp] at h
  obtain ⟨v, rfl⟩ := Option.isSome_iff_exists.1 hs
  simp only [Option.get!_some]
  by_cases hlex : lexical_spec A abs cls nm true
  · exact LexPost_mem hl (h.1 hlex)
  · by_cases hm : nm ∈ A
    · have := (h.2 hlex).1 hm
      simp only [Option.some.injEq] at this
      subst this; exact hm
    · have := (h.2 hlex).2 hm
      simp at this

theorem resolve.wf :
    ∀ (all_names : List (List U32)) (context : List (List U32)) (absolute : Bool) (is_class : Bool) («name» : List U32) (r : Option (List U32)), resolve_spec all_names context absolute is_class «name» r →
      (lexical_spec all_names absolute is_class «name» true → (match r with | .some full_0 => ∀ k : ℤ, 0 ≤ k → k < ((context.length : ℤ) + 1) → (binds_pre all_names context k «name») | _ => True)) ∧
      (lexical_spec all_names absolute is_class «name» true → (match r with | .some full_0 => ∀ k : ℤ, 0 ≤ k → k < ((context.length : ℤ) + 1) → ∀ i : ℤ, 1 ≤ i → i < ((«name».length : ℤ) + 1) → (0 ≤ 0 ∧ 0 ≤ i ∧ i ≤ («name».length : ℤ)) ∧ (qualify_pre context k ((«name».drop 0).take i.toNat)) | _ => True)) ∧
      (lexical_spec all_names absolute is_class «name» true → (match r with | .some full_0 => ∀ k : ℤ, 0 ≤ k → k < ((context.length : ℤ) + 1) → (qualify_pre context k «name») | _ => True)) ∧
      (lexical_spec all_names absolute is_class «name» true → (match r with | .some full_0 => True | .none => ∀ k : ℤ, 0 ≤ k → k < ((context.length : ℤ) + 1) → (binds_pre all_names context k «name»))) ∧
      (lexical_spec all_names absolute is_class «name» true → (match r with | .some full_0 => True | .none => ∀ k : ℤ, 0 ≤ k → k < ((context.length : ℤ) + 1) → binds_spec all_names context k «name» true → ∀ i : ℤ, 1 ≤ i → i < ((«name».length : ℤ) + 1) → (0 ≤ 0 ∧ 0 ≤ i ∧ i ≤ («name».length : ℤ)) ∧ (qualify_pre context k ((«name».drop 0).take i.toNat)))) ∧
      (r.isSome = true → (r.isSome = true)) := by
  intro A C abs cls nm r h
  have hl : 1 ≤ nm.length := by have := h.1.1; omega
  refine ⟨?_, ?_, ?_, ?_, ?_, fun x => x⟩ <;> intro _ <;> cases r <;>
    simp only [binds_pre, qualify_pre] <;> intros <;> omega

theorem resolve.impl_correct :
    ∀ (all_names : Aeneas.Std.Slice (alloc.vec.Vec U32)) (context : Aeneas.Std.Slice (alloc.vec.Vec U32)) (absolute : Bool) (is_class : Bool) («name» : Aeneas.Std.Slice U32), resolve_pre (all_names.val.map (fun (y : alloc.vec.Vec U32) => y.val)) (context.val.map (fun (y : alloc.vec.Vec U32) => y.val)) absolute is_class «name».val →
      RbsResolver.spec.resolve all_names context absolute is_class «name» ⦃ r => resolve_spec (all_names.val.map (fun (y : alloc.vec.Vec U32) => y.val)) (context.val.map (fun (y : alloc.vec.Vec U32) => y.val)) absolute is_class «name».val r ⦄ := by
  intro all C abs cls nm h
  unfold RbsResolver.spec.resolve
  refine WP.spec_mono (resolve_impl all C abs cls nm h) ?_
  intro r hr
  cases r <;> simpa using hr

end RbsResolver.Proofs
