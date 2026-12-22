/-!
The arithmetic of `rtl/mandel.v`: signed Q4.24 numbers as integers (1.0 = 2^24), products
truncated towards zero.
-/
namespace Mandel

/-- `a^2` in Q4.24. -/
def sq (a : Int) : Nat := a.natAbs * a.natAbs / 2 ^ 24

/-- `2ab` in Q4.24. -/
def twice (a b : Int) : Int :=
  let m : Int := (a.natAbs * b.natAbs / 2 ^ 23 : Nat)
  if (a < 0) = (b < 0) then m else -m

/-- `|z|^2 > 4`. -/
def escaped (x y : Int) : Bool := sq x + sq y > 2 ^ 26

def step (cx cy x y : Int) : Int × Int :=
  ((sq x : Int) - (sq y : Int) + cx, twice x y + cy)

def run (cx cy : Int) : Nat → Int → Int → Nat → Nat
  | 0, _, _, n => n
  | fuel + 1, x, y, n =>
    if escaped x y then n
    else run cx cy fuel (step cx cy x y).1 (step cx cy x y).2 (n + 1)

/-- What the hardware returns for a point. -/
def count (cx cy : Int) (maxit : Nat) : Nat := run cx cy maxit 0 0 0

theorem run_le (cx cy : Int) (fuel : Nat) (x y : Int) (n : Nat) :
    run cx cy fuel x y n ≤ n + fuel := by
  induction fuel generalizing x y n with
  | zero => simp [run]
  | succ k ih =>
    rw [run]
    split
    · omega
    · have := ih (step cx cy x y).1 (step cx cy x y).2 (n + 1); omega

theorem count_le (cx cy : Int) (maxit : Nat) : count cx cy maxit ≤ maxit := by
  have := run_le cx cy maxit 0 0 0
  simp only [count]; omega

/-- The points the hardware ever holds: it steps on only from a point that has not escaped. -/
inductive Reach (cx cy : Int) : Int → Int → Prop
  | zero : Reach cx cy 0 0
  | next {x y} : Reach cx cy x y → escaped x y = false →
      Reach cx cy (step cx cy x y).1 (step cx cy x y).2

theorem reach_cases {cx cy x y : Int} (h : Reach cx cy x y) :
    (x = 0 ∧ y = 0) ∨ (x = cx ∧ y = cy) ∨ escaped cx cy = false := by
  induction h with
  | zero => exact Or.inl ⟨rfl, rfl⟩
  | next _ inside ih =>
    rcases ih with ⟨hx, hy⟩ | ⟨hx, hy⟩ | hc
    · subst hx; subst hy
      refine Or.inr (Or.inl ?_)
      simp [step, sq, twice]
    · subst hx; subst hy
      exact Or.inr (Or.inr inside)
    · exact Or.inr (Or.inr hc)

theorem natAbs_le_of_sq_le {a : Int} (h : sq a ≤ 2 ^ 26) : a.natAbs ≤ 2 ^ 25 := by
  apply Decidable.byContradiction
  intro big
  have big' : 2 ^ 25 + 1 ≤ a.natAbs := by omega
  have := Nat.mul_le_mul big' big'
  simp only [sq] at h
  omega

theorem two_mul_le (a b : Nat) : 2 * (a * b) ≤ a * a + b * b := by
  rcases Nat.le_total a b with h | h
  · obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le h
    simp only [Nat.mul_add, Nat.add_mul, Nat.mul_comm d a]
    omega
  · obtain ⟨d, rfl⟩ := Nat.exists_eq_add_of_le h
    simp only [Nat.mul_add, Nat.add_mul, Nat.mul_comm d b]
    omega

/-- No value the hardware computes leaves the 28-bit range, for any point that fits in it. -/
theorem no_overflow {cx cy x y : Int} (hcx : cx.natAbs < 2 ^ 27) (hcy : cy.natAbs < 2 ^ 27)
    (h : Reach cx cy x y) : x.natAbs < 2 ^ 27 ∧ y.natAbs < 2 ^ 27 := by
  induction h with
  | zero => simp
  | next before inside ih =>
    rename_i x y
    rcases reach_cases before with ⟨hx, hy⟩ | hc
    · subst hx; subst hy
      simpa [step, sq, twice] using And.intro hcx hcy
    · have hc : escaped cx cy = false := by
        rcases hc with ⟨hx, hy⟩ | hc
        · subst hx; subst hy; exact inside
        · exact hc
      simp only [escaped, decide_eq_false_iff_not, Nat.not_lt] at inside hc
      have cxs : cx.natAbs ≤ 2 ^ 25 := natAbs_le_of_sq_le (by omega)
      have cys : cy.natAbs ≤ 2 ^ 25 := natAbs_le_of_sq_le (by omega)
      have cross : x.natAbs * y.natAbs / 2 ^ 23 ≤ 2 ^ 26 + 1 := by
        have := two_mul_le x.natAbs y.natAbs
        simp only [sq] at inside
        omega
      constructor
      · simp only [step]; omega
      · simp only [step, twice]
        split <;> omega

/-- The corner points the board accepts. -/
def accepted (x0 y0 : Int) (d : Nat) : Prop :=
  x0.natAbs ≤ 5 * 2 ^ 23 ∧ y0.natAbs ≤ 5 * 2 ^ 23 ∧ 0 < d ∧ d ≤ 2 ^ 19

/-- Every pixel of an accepted 160 x 120 view fits, so `no_overflow` applies to it. -/
theorem pixels_fit {x0 y0 : Int} {d col row : Nat} (h : accepted x0 y0 d)
    (hc : col < 160) (hr : row < 120) :
    (x0 + (col * d : Nat)).natAbs < 2 ^ 27 ∧ (y0 + (row * d : Nat)).natAbs < 2 ^ 27 := by
  obtain ⟨hx, hy, _, hd⟩ := h
  have a : col * d ≤ 159 * 2 ^ 19 := Nat.mul_le_mul (by omega) hd
  have b : row * d ≤ 119 * 2 ^ 19 := Nat.mul_le_mul (by omega) hd
  generalize col * d = p at *
  generalize row * d = q at *
  omega

end Mandel
