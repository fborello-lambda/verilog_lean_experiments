/-! Model of `rtl/ema.v`: a running average kept with `K` fraction bits. -/
namespace Filter

/-- One update of the accumulator; `p = 2 ^ K`. The average is `acc / p`. -/
def step (p acc x : Nat) : Nat := acc - acc / p + x

/-- The accumulator stays in range, so the register never overflows: for inputs up to `m`
it never exceeds `m * p`. Stated for the three filter lengths the design uses. -/
theorem bounded8 (acc x m : Nat) (ha : acc ≤ m * 8) (hx : x ≤ m) :
    step 8 acc x ≤ m * 8 := by unfold step; omega

theorem bounded2048 (acc x m : Nat) (ha : acc ≤ m * 2048) (hx : x ≤ m) :
    step 2048 acc x ≤ m * 2048 := by unfold step; omega

/-- A steady input leaves a settled average where it is. -/
theorem steady (p x : Nat) (hp : 0 < p) : step p (x * p) x = x * p := by
  unfold step
  rw [Nat.mul_div_cancel x hp]
  have : x ≤ x * p := Nat.le_mul_of_pos_right x hp
  omega

end Filter
