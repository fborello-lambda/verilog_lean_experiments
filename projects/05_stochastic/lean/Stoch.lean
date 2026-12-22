import Std.Tactic.BVDecide

/-! Model of `rtl/stoch.v`: multiplying two bytes by ANDing two random bit streams. -/

namespace Stoch

/-- One step of the 16-bit shift register. -/
def lfsr1 (s : BitVec 16) : BitVec 16 :=
  s <<< 1 ||| ((s >>> 15 ^^^ s >>> 13 ^^^ s >>> 12 ^^^ s >>> 10) &&& 1)

/-- Sixteen steps, taken in one clock cycle so consecutive samples share no bits. -/
def leap (s : BitVec 16) : BitVec 16 :=
  lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1
    (lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1 (lfsr1 s)))))))))))))))

/-- One output bit. Correlated streams reuse the same random byte for both inputs. -/
def bit (a b : Nat) (correlated : Bool) (s : BitVec 16) : Bool :=
  let r₁ := s.toNat % 256
  let r₂ := if correlated then r₁ else s.toNat / 256
  r₁ < a && r₂ < b

/-- Ones among the first `n` samples, starting from state `s`. -/
def count (a b : Nat) (correlated : Bool) : Nat → BitVec 16 → Nat
  | 0, _ => 0
  | n + 1, s => (bit a b correlated s).toNat + count a b correlated n (leap s)

/-- With one shared random byte the AND computes the minimum, not the product. -/
theorem correlated_is_min (a b : Nat) (s : BitVec 16) :
    bit a b true s = decide (s.toNat % 256 < min a b) := by
  simp [bit, Nat.lt_min]

/-- The generator never loses states: two states never step to the same one. -/
theorem lfsr1_injective (x y : BitVec 16) (h : lfsr1 x = lfsr1 y) : x = y := by
  unfold lfsr1 at h
  bv_decide

/-- It never reaches the stuck state zero from another state. -/
theorem lfsr1_nonzero (x : BitVec 16) (h : lfsr1 x = 0) : x = 0 := by
  unfold lfsr1 at h
  bv_decide

/-- How many of the values `0 .. n-1` are below `a`. -/
theorem below (a n : Nat) : (List.range n).countP (· < a) = min a n := by
  induction n with
  | zero => simp
  | succ n ih =>
    rw [List.range_succ, List.countP_append, ih]
    by_cases h : n < a <;> simp [h] <;> omega

/-- Over every pair of random bytes exactly `a * b` pairs give a one: the AND multiplies. -/
theorem independent_product (a b : Nat) (ha : a ≤ 256) (hb : b ≤ 256) :
    ((List.range 256).map fun x =>
      if x < a then (List.range 256).countP (· < b) else 0).sum = a * b := by
  have h : ∀ n, ((List.range n).map fun x => if x < a then b else 0).sum = min a n * b := by
    intro n
    induction n with
    | zero => simp
    | succ n ih =>
      rw [List.range_succ, List.map_append, List.sum_append, ih]
      by_cases hn : n < a
      · have e₁ : min a (n + 1) = n + 1 := by omega
        have e₂ : min a n = n := by omega
        simp [hn, e₁, e₂, Nat.succ_mul]
      · have e : min a (n + 1) = min a n := by omega
        simp [hn, e]
  simp only [below, Nat.min_eq_left hb]
  rw [h, Nat.min_eq_left ha]

end Stoch
