import Aeneas
import RbsResolver.Spec
import RbsResolver.Vocab

/-! Specification-level characterizations: `join` is `++`, `qualify` is `qual`,
    `binds … true` is `Binder`, and `resolve_spec` is `LexPost` on the lexical side. -/

open Aeneas Std Result
open RbsResolver.Spec
open scoped Classical

namespace RbsResolver.Proofs

theorem join_iff (ns nm full : List U32) : join_spec ns nm full ↔ full = ns ++ nm := by
  unfold join_spec join_pre
  constructor
  · rintro ⟨-, hlen, h1, h2⟩
    simp only [List.drop_zero, Int.toNat_natCast] at h1 h2
    have e : ((full.length : ℤ) - (ns.length : ℤ)).toNat = (full.drop ns.length).length := by
      simp
    rw [e, List.take_of_length_le (Nat.le_refl _)] at h2
    rw [← List.take_append_drop ns.length full, h1, h2]
  · rintro rfl
    refine ⟨trivial, by simp, by simp, ?_⟩
    simp

/-- `nm` qualified by the `k`-th scope (`k = C.length` is the root). -/
def qual (C : List (List U32)) (k : ℕ) (s : List U32) : List U32 :=
  if k < C.length then C[k]! ++ s else s

theorem qualify_iff (C : List (List U32)) (k : ℤ) (s full : List U32) :
    qualify_spec C k s full ↔ (0 ≤ k ∧ k ≤ C.length) ∧ full = qual C k.toNat s := by
  unfold qualify_spec qualify_pre qual
  rw [join_iff]
  constructor
  · rintro ⟨hk, h1, h2⟩
    refine ⟨hk, ?_⟩
    by_cases hlt : k < C.length
    · rw [if_pos (by omega)]; exact h1 hlt
    · rw [if_neg (by omega)]; exact h2 hlt
  · rintro ⟨hk, rfl⟩
    refine ⟨hk, fun hlt => ?_, fun hlt => ?_⟩
    · rw [if_pos (by omega)]
    · rw [if_neg (by omega)]

def Q (A C : List (List U32)) (k : ℕ) (s : List U32) : Prop := qual C k s ∈ A

theorem exQ (A C : List (List U32)) (k : ℤ) (s : List U32) :
    (∃ v, qualify_spec C k s v ∧ v ∈ A) ↔ (0 ≤ k ∧ k ≤ C.length) ∧ Q A C k.toNat s := by
  simp only [qualify_iff, Q]
  constructor
  · rintro ⟨v, ⟨hk, rfl⟩, hv⟩; exact ⟨hk, hv⟩
  · rintro ⟨hk, hv⟩; exact ⟨_, ⟨hk, rfl⟩, hv⟩

def Binder (A C : List (List U32)) (nm : List U32) (k : ℕ) : Prop :=
  k ≤ C.length ∧ Q A C k (nm.take 1) ∧ ∀ j < k, ¬ Q A C j (nm.take 1)

theorem binds_true (A C : List (List U32)) (k : ℤ) (nm : List U32) :
    binds_spec A C k nm true ↔ 0 ≤ k ∧ 1 ≤ nm.length ∧ Binder A C nm k.toNat := by
  unfold binds_spec binds_pre Binder
  simp only [List.drop_zero, exQ, true_iff]
  constructor
  · rintro ⟨⟨hk, hl⟩, ⟨_, hq⟩, hj⟩
    refine ⟨hk.1, by omega, by omega, hq, fun j hj' hq' => ?_⟩
    exact hj (j : ℤ) (by omega) (by omega) ⟨⟨by omega, by omega⟩, by simpa using hq'⟩
  · rintro ⟨h0, hl, hle, hq, hj⟩
    refine ⟨⟨⟨h0, by omega⟩, by omega⟩, ⟨⟨h0, by omega⟩, hq⟩, fun j hj0 hjk => ?_⟩
    rintro ⟨_, hq'⟩
    exact hj j.toNat (by omega) hq'

theorem Binder_unique {A C : List (List U32)} {nm : List U32} {k₁ k₂ : ℕ}
    (h₁ : Binder A C nm k₁) (h₂ : Binder A C nm k₂) : k₁ = k₂ := by
  rcases Nat.lt_trichotomy k₁ k₂ with h | h | h
  · exact absurd h₁.2.1 (h₂.2.2 _ h)
  · exact h
  · exact absurd h₂.2.1 (h₁.2.2 _ h)

theorem lexical_iff (A : List (List U32)) (abs cls : Bool) (nm : List U32) :
    lexical_spec A abs cls nm true ↔ (abs = true → nm.length = 1 ∧ cls = false ∧ nm ∉ A) := by
  unfold lexical_spec lexical_pre
  simp only [true_iff, true_and]
  constructor
  · intro h ha; obtain ⟨⟨h1, h2⟩, h3⟩ := h ha; exact ⟨by omega, by simpa using h2, h3⟩
  · intro h ha; obtain ⟨h1, h2, h3⟩ := h ha; exact ⟨⟨by omega, by simp [h2]⟩, h3⟩

def LexPost (A C : List (List U32)) (nm : List U32) (r : Option (List U32)) : Prop :=
  match r with
  | some v => ∃ k, Binder A C nm k ∧
      (∀ n, 1 ≤ n → n ≤ nm.length → Q A C k (nm.take n)) ∧ v = qual C k nm
  | none => ∀ k, Binder A C nm k → ∃ n, 1 ≤ n ∧ n ≤ nm.length ∧ ¬ Q A C k (nm.take n)

theorem resolve_spec_iff {A C : List (List U32)} {abs cls : Bool} {nm : List U32}
    {r : Option (List U32)} (h : resolve_pre A C abs cls nm) :
    resolve_spec A C abs cls nm r ↔
      (lexical_spec A abs cls nm true → LexPost A C nm r) ∧
      (¬ lexical_spec A abs cls nm true → ((nm ∈ A → r = some nm) ∧ (nm ∉ A → r = none))) := by
  have hl : 1 ≤ nm.length := by have := h.1; omega
  unfold resolve_spec
  rw [and_iff_right h]
  apply and_congr _ Iff.rfl
  apply imp_congr_right
  intro _
  cases r with
  | some v =>
    simp only [LexPost]
    constructor
    · rintro ⟨k, hk0, hk1, hb, hall, hq⟩
      rw [binds_true] at hb
      rw [qualify_iff] at hq
      refine ⟨k.toNat, hb.2.2, fun n h1 h2 => ?_, hq.2⟩
      have := (exQ _ _ _ _).1 (hall n (by omega) (by omega))
      simpa using this.2
    · rintro ⟨k, hB, hall, hv⟩
      refine ⟨k, by omega, by have := hB.1; omega, (binds_true _ _ _ _).2 ⟨by omega, hl, by simpa using hB⟩,
        fun i h1 h2 => (exQ _ _ _ _).2 ⟨⟨by omega, by have := hB.1; omega⟩, ?_⟩,
        (qualify_iff _ _ _ _).2 ⟨⟨by omega, by have := hB.1; omega⟩, by simpa using hv⟩⟩
      simpa using hall i.toNat (by omega) (by omega)
  | none =>
    simp only [LexPost]
    constructor
    · intro hall k hB
      obtain ⟨i, h1, h2, hn⟩ := hall k (by omega) (by have := hB.1; omega)
        ((binds_true _ _ _ _).2 ⟨by omega, hl, by simpa using hB⟩)
      refine ⟨i.toNat, by omega, by omega, fun hq => hn ?_⟩
      exact (exQ _ _ _ _).2 ⟨⟨by omega, by have := hB.1; omega⟩, by simpa using hq⟩
    · intro hall k hk0 hk1 hb
      rw [binds_true] at hb
      obtain ⟨n, h1, h2, hn⟩ := hall k.toNat hb.2.2
      refine ⟨n, by omega, by omega, fun hq => hn ?_⟩
      have := ((exQ _ _ _ _).1 hq).2
      simpa using this

theorem LexPost_unique {A C : List (List U32)} {nm : List U32} {r₁ r₂ : Option (List U32)}
    (h₁ : LexPost A C nm r₁) (h₂ : LexPost A C nm r₂) : r₁ = r₂ := by
  cases r₁ with
  | some v₁ =>
    cases r₂ with
    | some v₂ =>
      obtain ⟨k₁, hB₁, -, rfl⟩ := h₁
      obtain ⟨k₂, hB₂, -, rfl⟩ := h₂
      rw [Binder_unique hB₁ hB₂]
    | none =>
      obtain ⟨k₁, hB₁, hall, -⟩ := h₁
      obtain ⟨n, h1, h2, hn⟩ := h₂ k₁ hB₁
      exact absurd (hall n h1 h2) hn
  | none =>
    cases r₂ with
    | some v₂ =>
      obtain ⟨k₂, hB₂, hall, -⟩ := h₂
      obtain ⟨n, h1, h2, hn⟩ := h₁ k₂ hB₂
      exact absurd (hall n h1 h2) hn
    | none => rfl

theorem LexPost_mem {A C : List (List U32)} {nm : List U32} {v : List U32}
    (hl : 1 ≤ nm.length) (h : LexPost A C nm (some v)) : v ∈ A := by
  obtain ⟨k, -, hall, rfl⟩ := h
  have := hall nm.length hl (Nat.le_refl _)
  simpa [Q] using this

end RbsResolver.Proofs
