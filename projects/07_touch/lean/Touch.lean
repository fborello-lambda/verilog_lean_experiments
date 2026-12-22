/-! Model of `rtl/level.v`: how many LEDs a reading lights. -/

namespace Touch

/-- `count` oscillations seen against a `baseline` with no finger. A finger adds capacitance,
so it lowers `count`. LED `k` needs a drop of more than `k` steps. -/
def level (baseline count sens : Nat) : Nat :=
  let drop := baseline - count
  let step := baseline >>> sens
  [1, 2, 3, 4, 5, 6].countP fun k => k * step < drop

theorem level_le_six (b c s : Nat) : level b c s ≤ 6 := by
  unfold level
  exact List.countP_le_length

/-- Nothing lights unless the oscillator slowed down. -/
theorem level_idle (b c s : Nat) (h : b ≤ c) : level b c s = 0 := by
  have : b - c = 0 := by omega
  simp [level, this]

/-- A closer finger (a lower count) never lights fewer LEDs. -/
theorem level_monotone (b s c₁ c₂ : Nat) (h : c₁ ≤ c₂) : level b c₂ s ≤ level b c₁ s := by
  unfold level
  apply List.countP_mono_left
  intro k _ hk
  simp only [decide_eq_true_eq] at hk ⊢
  omega

end Touch
