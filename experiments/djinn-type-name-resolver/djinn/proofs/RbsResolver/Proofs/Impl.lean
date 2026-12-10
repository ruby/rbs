import Aeneas
import RbsResolver.Spec
import RbsResolver.Vocab
import RbsResolver.Code.Funs
import RbsResolver.Proofs.Basic

/-! Hoare specs of the solution's helpers: `is_join`, `find_join`, `finish`, the scope loop. -/

open Aeneas Std Result
open RbsResolver.Spec
open RbsResolver
open scoped Classical

namespace RbsResolver.Proofs

theorem clone_u32_spec (v : alloc.vec.Vec U32) :
    alloc.vec.CloneVec.clone core.clone.CloneU32 v ⦃ w => w.val = v.val ⦄ := by
  unfold alloc.vec.CloneVec.clone
  step*
  subst_vars; rfl

@[simp] theorem deref_val (v : alloc.vec.Vec U32) : (alloc.vec.Vec.deref v).val = v.val := by
  simp [alloc.vec.Vec.deref]

theorem target_get(ns nm : List U32) (p n i : ℕ) (hp : p ≤ ns.length) (hn : n ≤ nm.length)
    (hi : i < p + n) :
    (ns.take p ++ nm.take n)[i]? = if i < p then ns[i]? else nm[i - p]? := by
  split
  · rw [List.getElem?_append_left (by simp; omega), List.getElem?_take]
    simp [*]
  · rw [List.getElem?_append_right (by simp; omega), List.getElem?_take]
    simp only [List.length_take]
    rw [if_pos (by omega)]
    congr 1; omega

theorem is_join_loop_spec (full ns nm : Aeneas.Std.Slice U32) (p : Usize) (n : ℕ) (i : Usize)
    (hp : p.val ≤ ns.val.length) (hn : n ≤ nm.val.length) (hl : full.val.length = p.val + n)
    (hi : i.val ≤ full.val.length)
    (hpre : ∀ t < i.val, full.val[t]? = (ns.val.take p.val ++ nm.val.take n)[t]?) :
    solution.is_join_loop full ns p nm i
      ⦃ b => (b = true ↔ full.val = ns.val.take p.val ++ nm.val.take n) ⦄ := by
  unfold solution.is_join_loop
  apply loop.spec_decr_nat (fun i => full.val.length - i.val)
    (fun i => i.val ≤ full.val.length ∧
      ∀ t < i.val, full.val[t]? = (ns.val.take p.val ++ nm.val.take n)[t]?)
  · rintro i ⟨hi, hpre⟩
    unfold solution.is_join_loop.body
    step*
    · rename_i hlt
      have hil : i.val < full.val.length := by scalar_tac
      have hT := target_get ns.val nm.val p.val n i.val hp hn (by omega)
      split <;> rename_i hip
      · rw [if_pos (by scalar_tac)] at hT
        step*
        · rename_i hne
          simp only [reduceCtorEq, false_iff]
          intro heq
          simp only [bne_iff_ne, ne_eq] at hne
          apply hne
          have := congrArg (fun l => l[i.val]?) heq
          rw [hT, List.getElem?_eq_getElem (by scalar_tac), List.getElem?_eq_getElem (by scalar_tac)] at this
          simp only [Option.some.injEq] at this
          simp_all
        · refine ⟨by scalar_tac, fun t ht => ?_, by scalar_tac⟩
          by_cases hti : t < i.val
          · exact hpre t hti
          · have : t = i.val := by scalar_tac
            subst this
            rw [hT, List.getElem?_eq_getElem (by scalar_tac), List.getElem?_eq_getElem (by scalar_tac)]
            congr 1
            rw [UScalar.eq_equiv]
            first | assumption | simp_all
      · rw [if_neg (by scalar_tac)] at hT
        step*
        · rename_i hne
          simp only [reduceCtorEq, false_iff]
          intro heq
          simp only [bne_iff_ne, ne_eq] at hne
          apply hne
          have := congrArg (fun l => l[i.val]?) heq
          rw [hT, List.getElem?_eq_getElem (by scalar_tac), List.getElem?_eq_getElem (by scalar_tac)] at this
          simp only [Option.some.injEq] at this
          simp_all
        · refine ⟨by scalar_tac, fun t ht => ?_, by scalar_tac⟩
          by_cases hti : t < i.val
          · exact hpre t hti
          · have : t = i.val := by scalar_tac
            subst this
            rw [hT, List.getElem?_eq_getElem (by scalar_tac), List.getElem?_eq_getElem (by scalar_tac)]
            congr 1
            rw [UScalar.eq_equiv]
            first | assumption | simp_all
    · rename_i hge
      have hil : i.val = full.val.length := by scalar_tac
      simp only [true_iff]
      apply List.ext_getElem?
      intro t
      by_cases ht : t < i.val
      · exact hpre t ht
      · rw [List.getElem?_eq_none (by omega), List.getElem?_eq_none (by simp; omega)]
  · exact ⟨hi, hpre⟩

@[step]
theorem is_join_spec (full ns nm : Aeneas.Std.Slice U32) (p n : Usize)
    (hp : p.val ≤ ns.val.length) (hn : n.val ≤ nm.val.length) :
    solution.is_join full ns p nm n
      ⦃ b => (b = true ↔ full.val = ns.val.take p.val ++ nm.val.take n.val) ⦄ := by
  unfold solution.is_join
  step*
  · rename_i h
    simp only [reduceCtorEq, false_iff]
    intro heq
    have := congrArg List.length heq
    simp only [List.length_append, List.length_take] at this
    scalar_tac
  · rename_i h
    simp only [reduceCtorEq, false_iff]
    intro heq
    have := congrArg List.length heq
    simp only [List.length_append, List.length_take] at this
    simp only [bne_iff_ne, ne_eq] at h
    apply h
    rw [UScalar.eq_equiv]
    scalar_tac
  · rename_i h
    simp only [bne_iff_ne, ne_eq, Decidable.not_not] at h
    subst h
    exact is_join_loop_spec full ns nm p i2.val 0#usize hp hn (by scalar_tac) (by simp)
      (by simp)

def FJPost (all : Aeneas.Std.Slice (alloc.vec.Vec U32)) (T : List U32) (o : Option Usize) : Prop :=
  match o with
  | some j => j.val < all.val.length ∧ (all.val[j.val]!).val = T
  | none => T ∉ all.val.map (fun y => y.val)

theorem find_join_loop_spec (all : Aeneas.Std.Slice (alloc.vec.Vec U32))
    (ns nm : Aeneas.Std.Slice U32) (p n : Usize) (j : Usize)
    (hp : p.val ≤ ns.val.length) (hn : n.val ≤ nm.val.length)
    (hj : j.val ≤ all.val.length)
    (hpre : ∀ t < j.val, (all.val[t]!).val ≠ ns.val.take p.val ++ nm.val.take n.val) :
    solution.find_join_loop all ns p nm n j
      ⦃ o => FJPost all (ns.val.take p.val ++ nm.val.take n.val) o ⦄ := by
  unfold solution.find_join_loop
  apply loop.spec_decr_nat (fun j => all.val.length - j.val)
    (fun j => j.val ≤ all.val.length ∧
      ∀ t < j.val, (all.val[t]!).val ≠ ns.val.take p.val ++ nm.val.take n.val)
  · rintro j ⟨hj, hpre⟩
    unfold solution.find_join_loop.body
    step*
    · rename_i hb
      refine ⟨by scalar_tac, ?_⟩
      rw [Djinn.Vocab.val_getElem! _ _ (by scalar_tac)]
      have := b_post.1 hb
      rw [deref_val, v_post] at this
      exact this
    · rename_i hb
      refine ⟨by scalar_tac, fun t ht => ?_, by scalar_tac⟩
      by_cases htj : t < j.val
      · exact hpre t htj
      · have : t = j.val := by scalar_tac
        subst this
        rw [Djinn.Vocab.val_getElem! _ _ (by scalar_tac)]
        intro h
        apply hb
        rw [b_post, deref_val, v_post]
        exact h
    · simp only [FJPost]
      intro hm
      rw [List.mem_map] at hm
      obtain ⟨y, hy, hyT⟩ := hm
      obtain ⟨t, ht, rfl⟩ := List.mem_iff_getElem.1 hy
      apply hpre t (by scalar_tac)
      rw [Djinn.Vocab.val_getElem! _ _ ht]
      exact hyT
  · exact ⟨hj, hpre⟩

@[step]
theorem find_join_spec (all : Aeneas.Std.Slice (alloc.vec.Vec U32))
    (ns nm : Aeneas.Std.Slice U32) (p n : Usize)
    (hp : p.val ≤ ns.val.length) (hn : n.val ≤ nm.val.length) :
    solution.find_join all ns p nm n
      ⦃ o => FJPost all (ns.val.take p.val ++ nm.val.take n.val) o ⦄ := by
  unfold solution.find_join
  exact find_join_loop_spec all ns nm p n 0#usize hp hn (by simp) (by simp)

theorem FJ_mem {all : Aeneas.Std.Slice (alloc.vec.Vec U32)} {T : List U32} {j : Usize}
    (h : FJPost all T (some j)) : T ∈ all.val.map (fun y => y.val) := by
  obtain ⟨hj, hT⟩ := h
  rw [← hT]
  exact List.mem_map_of_mem (Djinn.Vocab.getElem!_mem _ _ hj)

def FinPost (all : Aeneas.Std.Slice (alloc.vec.Vec U32)) (ns nm : List U32) (p : ℕ)
    (r : Option (alloc.vec.Vec U32)) : Prop :=
  match r with
  | some v => v.val = ns.take p ++ nm ∧
      ∀ n, 1 ≤ n → n ≤ nm.length → ns.take p ++ nm.take n ∈ all.val.map (fun y => y.val)
  | none => ∃ n, 1 ≤ n ∧ n ≤ nm.length ∧ ns.take p ++ nm.take n ∉ all.val.map (fun y => y.val)

theorem finish_loop_spec (all : Aeneas.Std.Slice (alloc.vec.Vec U32))
    (ns nm : Aeneas.Std.Slice U32) (p : Usize) (i : Usize)
    (hp : p.val ≤ ns.val.length) (hl : 1 ≤ nm.val.length)
    (hi : i.val ≤ nm.val.length)
    (hpre : ∀ n, 1 ≤ n → n ≤ i.val →
      ns.val.take p.val ++ nm.val.take n ∈ all.val.map (fun y => y.val)) :
    solution.finish_loop all ns p nm i ⦃ r => FinPost all ns.val nm.val p.val r ⦄ := by
  unfold solution.finish_loop
  apply loop.spec_decr_nat (fun i => nm.val.length - i.val)
    (fun i => i.val ≤ nm.val.length ∧ ∀ n, 1 ≤ n → n ≤ i.val →
      ns.val.take p.val ++ nm.val.take n ∈ all.val.map (fun y => y.val))
  · rintro i ⟨hi, hpre⟩
    unfold solution.finish_loop.body
    step*
    · rename_i ho; subst ho
      exact ⟨i2.val, by scalar_tac, by scalar_tac, o_post⟩
    · rename_i ho; subst ho
      refine ⟨by scalar_tac, fun n h1 h2 => ?_, by scalar_tac⟩
      by_cases hni : n ≤ i.val
      · exact hpre n h1 hni
      · have : n = i2.val := by scalar_tac
        subst this
        exact FJ_mem o_post
    · rename_i ho; subst ho
      refine ⟨nm.val.length, hl, Nat.le_refl _, ?_⟩
      simpa [FJPost] using o_post
    · rename_i ho; subst ho
      exact o_post.1
    · rename_i ho; subst ho
      step with clone_u32_spec
      refine ⟨?_, fun n h1 h2 => hpre n h1 (by scalar_tac)⟩
      have := o_post.2
      rw [Djinn.Vocab.val_getElem! _ _ o_post.1] at this
      rw [v1_post, v_post, this]
      simp
  · exact ⟨hi, hpre⟩

@[step]
theorem finish_spec (all : Aeneas.Std.Slice (alloc.vec.Vec U32))
    (ns nm : Aeneas.Std.Slice U32) (p : Usize)
    (hp : p.val ≤ ns.val.length) (hl : 1 ≤ nm.val.length) :
    solution.finish all ns p nm ⦃ r => FinPost all ns.val nm.val p.val r ⦄ := by
  unfold solution.finish
  exact finish_loop_spec all ns nm p 0#usize hp hl (by simp) (by intro n h1 h2; simp at h2; omega)

theorem lex_of_fin {all : Aeneas.Std.Slice (alloc.vec.Vec U32)} {Cl : List (List U32)}
    {ns nm : List U32} {p k : ℕ} {r : Option (alloc.vec.Vec U32)}
    (hB : Binder (all.val.map (fun y => y.val)) Cl nm k)
    (hpref : ∀ s, ns.take p ++ s = qual Cl k s)
    (hfin : FinPost all ns nm p r) :
    LexPost (all.val.map (fun y => y.val)) Cl nm (r.map (fun y => y.val)) := by
  cases r with
  | some w =>
    obtain ⟨hw, hall⟩ := hfin
    refine ⟨k, hB, fun n h1 h2 => ?_, ?_⟩
    · rw [Q, ← hpref]; exact hall n h1 h2
    · rw [← hpref]; exact hw
  | none =>
    intro k' hB'
    rw [Binder_unique hB' hB]
    obtain ⟨n, h1, h2, hn⟩ := hfin
    exact ⟨n, h1, h2, by rw [Q, ← hpref]; exact hn⟩

theorem Cl_get (C : Aeneas.Std.Slice (alloc.vec.Vec U32)) (k : ℕ) (hk : k < C.val.length) :
    (C.val.map (fun y => y.val))[k]! = (C.val[k]).val := by
  rw [Djinn.Vocab.val_getElem! _ _ (by simpa using hk)]
  simp

theorem lexical_lookup_loop_spec (all C : Aeneas.Std.Slice (alloc.vec.Vec U32))
    (nm : Aeneas.Std.Slice U32) (k : Usize)
    (hl : 1 ≤ nm.val.length) (hk : k.val ≤ C.val.length)
    (hpre : ∀ j < k.val, ¬ Q (all.val.map (fun y => y.val)) (C.val.map (fun y => y.val)) j
      (nm.val.take 1)) :
    solution.lexical_lookup_loop all C nm k ⦃ r =>
      LexPost (all.val.map (fun y => y.val)) (C.val.map (fun y => y.val)) nm.val
        (r.map (fun y => y.val)) ⦄ := by
  unfold solution.lexical_lookup_loop
  apply loop.spec_decr_nat (fun k => C.val.length - k.val)
    (fun k => k.val ≤ C.val.length ∧ ∀ j < k.val,
      ¬ Q (all.val.map (fun y => y.val)) (C.val.map (fun y => y.val)) j (nm.val.take 1))
  · rintro k ⟨hk, hpre⟩
    unfold solution.lexical_lookup_loop.body
    step*
    · rename_i ho; subst ho
      have hkl : k.val < C.val.length := by scalar_tac
      have hq : ∀ s, qual (C.val.map (fun y => y.val)) k.val s = v.val ++ s := by
        intro s
        simp only [qual, List.length_map, if_pos hkl, Cl_get C k.val hkl, v_post]
      refine ⟨by scalar_tac, fun j hj => ?_, by scalar_tac⟩
      by_cases hjk : j < k.val
      · exact hpre j hjk
      · have : j = k.val := by scalar_tac
        subst this
        intro hQ
        apply o_post
        rw [Q, hq] at hQ
        simpa using hQ
    · rename_i ho; subst ho
      have hkl : k.val < C.val.length := by scalar_tac
      have hq : ∀ s, qual (C.val.map (fun y => y.val)) k.val s = v.val ++ s := by
        intro s
        simp only [qual, List.length_map, if_pos hkl, Cl_get C k.val hkl, v_post]
      apply lex_of_fin (k := k.val) ⟨by simp; scalar_tac, ?_, hpre⟩ ?_ o1_post
      · rw [Q, hq]
        have := FJ_mem o_post
        simpa using this
      · intro s; rw [hq]; simp
    · rename_i ho; subst ho
      simp only [Option.map_none]
      intro k' hB'
      exfalso
      obtain ⟨hle, hQ, -⟩ := hB'
      by_cases hk' : k' < k.val
      · exact hpre k' hk' hQ
      · have : k' = (C.val.map (fun y => y.val)).length := by simp at hle ⊢; scalar_tac
        subst this
        simp only [Q, qual, Nat.lt_irrefl, if_false] at hQ
        apply o_post
        simpa using hQ
    · rename_i ho; subst ho
      apply lex_of_fin (k := C.val.length) ⟨by simp, ?_, fun j hj => hpre j (by scalar_tac)⟩ ?_ o1_post
      · have := FJ_mem o_post
        simp only [Q, qual, List.length_map, Nat.lt_irrefl, if_false]
        simpa using this
      · intro s; simp [qual]
  · exact ⟨hk, hpre⟩

@[step]
theorem lexical_lookup_spec (all C : Aeneas.Std.Slice (alloc.vec.Vec U32))
    (nm : Aeneas.Std.Slice U32) (hl : 1 ≤ nm.val.length) :
    solution.lexical_lookup all C nm ⦃ r =>
      LexPost (all.val.map (fun y => y.val)) (C.val.map (fun y => y.val)) nm.val
        (r.map (fun y => y.val)) ⦄ := by
  unfold solution.lexical_lookup
  exact lexical_lookup_loop_spec all C nm 0#usize hl (by simp) (by simp)

@[step]
theorem is_lexical_spec (abs cls : Bool) (len : Usize) (found : Bool) :
    solution.is_lexical abs cls len found
      ⦃ b => (b = true ↔ (abs = true → len.val = 1 ∧ cls = false ∧ found = false)) ⦄ := by
  unfold solution.is_lexical
  have hlen1 : len = 1#usize ↔ len.val = 1 := by rw [UScalar.eq_equiv]; simp
  cases abs <;> cases cls <;> cases found <;> by_cases h : len = 1#usize <;> simp_all

theorem self_lookup_spec (all : Aeneas.Std.Slice (alloc.vec.Vec U32)) (T : List U32)
    (o : Option Usize) (ho : FJPost all T o) :
    solution.self_lookup all o ⦃ r =>
      (T ∈ all.val.map (fun y => y.val) → r.map (fun y => y.val) = some T) ∧
      (T ∉ all.val.map (fun y => y.val) → r.map (fun y => y.val) = none) ⦄ := by
  unfold solution.self_lookup
  cases o with
  | none =>
    simp only [WP.spec_ok, Option.map_none, reduceCtorEq, imp_false]
    exact ⟨ho, fun _ => trivial⟩
  | some j =>
    have hm := FJ_mem ho
    obtain ⟨hj, hT⟩ := ho
    simp only
    step*
    step with clone_u32_spec
    refine ⟨fun _ => ?_, fun hn => absurd hm hn⟩
    rw [Djinn.Vocab.val_getElem! _ _ hj] at hT
    simp [v1_post, v_post, hT]

theorem resolve_impl(all C : Aeneas.Std.Slice (alloc.vec.Vec U32)) (abs cls : Bool)
    (nm : Aeneas.Std.Slice U32)
    (h : resolve_pre (all.val.map (fun y => y.val)) (C.val.map (fun y => y.val)) abs cls nm.val) :
    solution.resolve all C abs cls nm ⦃ r =>
      resolve_spec (all.val.map (fun y => y.val)) (C.val.map (fun y => y.val)) abs cls nm.val
        (r.map (fun y => y.val)) ⦄ := by
  have hl : 1 ≤ nm.val.length := by have := h.1; omega
  simp only [resolve_spec_iff h, lexical_iff]
  unfold solution.resolve
  step*
  have hT : List.take 0 nm.val ++ List.take nm.len.val nm.val = nm.val := by simp
  rw [hT] at self_idx_post
  have hself := self_lookup_spec all nm.val self_idx self_idx_post
  have hloop := lexical_lookup_spec all C nm hl
  have hlen : nm.len.val = nm.val.length := by simp
  have hfound : ∃ found : Bool, (found = false ↔ nm.val ∉ all.val.map (fun y => y.val)) ∧
      ∀ (P : Option (alloc.vec.Vec U32) → Prop),
        (do let b ← solution.is_lexical abs cls nm.len found
            if b = true then solution.lexical_lookup all C nm else solution.self_lookup all self_idx)
          ⦃ P ⦄ →
        (do
          let found ← (match (generalizing := false) self_idx with | none => ok false | some _ => ok true : Result Bool)
          let b ← solution.is_lexical abs cls nm.len found
          if b = true then solution.lexical_lookup all C nm else solution.self_lookup all self_idx)
          ⦃ P ⦄ := by
    cases self_idx with
    | none => exact ⟨false, ⟨fun _ => self_idx_post, fun _ => rfl⟩, fun P hP => by simpa using hP⟩
    | some j => exact ⟨true, ⟨fun h => (by cases h), fun h => absurd (FJ_mem self_idx_post) h⟩, fun P hP => by simpa using hP⟩
  obtain ⟨found, hfiff, hred⟩ := hfound
  refine hred _ ?_
  step*
end RbsResolver.Proofs
