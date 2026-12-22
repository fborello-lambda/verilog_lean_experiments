/-! Model of `rtl/calc.v`: the line parser, the arithmetic and the printed answer. -/
namespace Calc

inductive Op | add | sub | mul
  deriving DecidableEq, Repr

def Op.byte : Op → UInt8
  | .add => 43 | .sub => 45 | .mul => 42

def Op.ofByte (c : UInt8) : Option Op :=
  if c = 43 then some .add else if c = 45 then some .sub else if c = 42 then some .mul else none

def Op.apply : Op → Nat → Nat → Int
  | .add, a, b => a + b
  | .sub, a, b => (a : Int) - b
  | .mul, a, b => (a * b : Nat)

def isDigit (c : UInt8) : Bool := 48 ≤ c.toNat && c.toNat ≤ 57

/-- Value of a digit string. -/
def num (l : List UInt8) : Nat := l.foldl (fun n c => 10 * n + (c.toNat - 48)) 0

/-- What the specification accepts as a number: one or two digits. -/
def Operand (l : List UInt8) : Prop :=
  1 ≤ l.length ∧ l.length ≤ 2 ∧ l.all isDigit = true

/-- The registers of the parser. -/
structure St where
  bad : Bool := false
  na : Nat := 0
  a : Nat := 0
  nb : Nat := 0
  b : Nat := 0
  op : Option Op := none

/-- One byte that is not CR or LF. -/
def feed (s : St) (c : UInt8) : St :=
  if isDigit c = true ∧ s.op = none ∧ s.na ≠ 2 then
    { s with na := s.na + 1, a := 10 * s.a + (c.toNat - 48) }
  else if isDigit c = true ∧ s.op ≠ none ∧ s.nb ≠ 2 then
    { s with nb := s.nb + 1, b := 10 * s.b + (c.toNat - 48) }
  else if Op.ofByte c ≠ none ∧ s.op = none ∧ s.na ≠ 0 then
    { s with op := Op.ofByte c }
  else { s with bad := true }

def finish (s : St) : Option Int :=
  match s.op with
  | some o => if s.bad = false ∧ s.na ≠ 0 ∧ s.nb ≠ 0 then some (o.apply s.a s.b) else none
  | none => none

/-- The answer to one line; `none` is printed as ERR. -/
def eval (l : List UInt8) : Option Int := finish (l.foldl feed {})

/-! ## The parser accepts exactly the specified lines -/

/-- What a state that is not `bad` says about the bytes read so far. -/
def Inv (l : List UInt8) (s : St) : Prop :=
  s.bad = false →
    match s.op with
    | none => l.all isDigit = true ∧ s.na = l.length ∧ l.length ≤ 2 ∧ s.a = num l ∧
        s.nb = 0 ∧ s.b = 0
    | some o => ∃ x y, Operand x ∧ l = x ++ o.byte :: y ∧ y.all isDigit = true ∧
        s.na = x.length ∧ s.nb = y.length ∧ y.length ≤ 2 ∧ s.a = num x ∧ s.b = num y

theorem num_snoc (l : List UInt8) (c : UInt8) : num (l ++ [c]) = 10 * num l + (c.toNat - 48) := by
  simp [num, List.foldl_append]

theorem ofByte_byte (c : UInt8) (o : Op) (h : Op.ofByte c = some o) : c = o.byte := by
  unfold Op.ofByte at h
  split at h
  · cases h; assumption
  · split at h
    · cases h; assumption
    · split at h
      · cases h; assumption
      · cases h

theorem inv_feed (l : List UInt8) (s : St) (c : UInt8) (h : Inv l s) :
    Inv (l ++ [c]) (feed s c) := by
  unfold feed
  split
  next hc =>
    obtain ⟨hd, hop, hna⟩ := hc
    intro hb
    have := h hb
    simp only [hop] at this ⊢
    obtain ⟨hall, hlen, hle, ha, hnb, hb0⟩ := this
    refine ⟨by simp [List.all_append, hall, hd], by simp [hlen], by simp; omega,
      by simp [num_snoc, ha], hnb, hb0⟩
  next =>
    split
    next hc =>
      obtain ⟨hd, hop, hnb⟩ := hc
      intro hb
      have := h hb
      cases ho : s.op with
      | none => exact absurd ho hop
      | some o =>
        simp only [ho] at this ⊢
        obtain ⟨x, y, hx, hl, hy, hna, hlen, hle, ha, hbv⟩ := this
        refine ⟨x, y ++ [c], hx, by simp [hl], by simp [List.all_append, hy, hd], hna,
          by simp [hlen], by simp; omega, ha, by simp [num_snoc, hbv]⟩
    next =>
      split
      next hc =>
        obtain ⟨hcode, hop, hna⟩ := hc
        intro hb
        have := h hb
        simp only [hop] at this
        obtain ⟨hall, hlen, hle, ha, hnb, hb0⟩ := this
        cases ho : Op.ofByte c with
        | none => exact absurd ho hcode
        | some o =>
          simp only
          refine ⟨l, [], ⟨by omega, hle, hall⟩, by simp [ofByte_byte c o ho], rfl, hlen,
            hnb, by simp, ha, by simpa [num] using hb0⟩
      next => intro hb; cases hb

theorem inv_foldl (rest : List UInt8) :
    ∀ (l : List UInt8) (s : St), Inv l s → Inv (l ++ rest) (rest.foldl feed s) := by
  induction rest with
  | nil => intro l s h; simpa using h
  | cons c cs ih =>
    intro l s h
    have := ih (l ++ [c]) (feed s c) (inv_feed l s c h)
    simpa using this

theorem sound (l : List UInt8) (v : Int) (h : eval l = some v) :
    ∃ x o y, Operand x ∧ Operand y ∧ l = x ++ Op.byte o :: y ∧ v = o.apply (num x) (num y) := by
  have inv : Inv l (l.foldl feed {}) := by
    have := inv_foldl l [] {} (by intro _; simp [num])
    simpa using this
  unfold eval finish at h
  split at h
  next o ho =>
    split at h
    next hc =>
      obtain ⟨hb, _, hnb⟩ := hc
      have := inv hb
      simp only [ho] at this
      obtain ⟨x, y, hx, hl, hy, _, hlen, hle, ha, hbv⟩ := this
      refine ⟨x, o, y, hx, ⟨by omega, hle, hy⟩, hl, ?_⟩
      rw [← ha, ← hbv]; exact (Option.some.inj h).symm
    next => cases h
  next => cases h

theorem operand_cases (l : List UInt8) (h : Operand l) :
    (∃ c, isDigit c = true ∧ l = [c]) ∨
    (∃ c d, isDigit c = true ∧ isDigit d = true ∧ l = [c, d]) := by
  obtain ⟨h1, h2, h3⟩ := h
  match l, h1, h2, h3 with
  | [c], _, _, h3 => exact .inl ⟨c, by simpa using h3, rfl⟩
  | [c, d], _, _, h3 =>
    simp at h3
    exact .inr ⟨c, d, h3.1, h3.2, rfl⟩

theorem complete (x y : List UInt8) (o : Op) (hx : Operand x) (hy : Operand y) :
    eval (x ++ o.byte :: y) = some (o.apply (num x) (num y)) := by
  have hop : isDigit o.byte = false ∧ Op.ofByte o.byte = some o := by
    cases o <;> decide
  rcases operand_cases x hx with ⟨c, hc, rfl⟩ | ⟨c, d, hc, hd, rfl⟩ <;>
  rcases operand_cases y hy with ⟨e, he, rfl⟩ | ⟨e, f, he, hf, rfl⟩ <;>
  simp [eval, finish, feed, num, *]

/-- A line gets a number exactly when it is `operand op operand`, and it is the right one. -/
theorem eval_iff (l : List UInt8) (v : Int) :
    eval l = some v ↔
      ∃ x o y, Operand x ∧ Operand y ∧ l = x ++ Op.byte o :: y ∧ v = o.apply (num x) (num y) := by
  constructor
  · exact sound l v
  · rintro ⟨x, o, y, hx, hy, rfl, rfl⟩
    exact complete x y o hx hy

/-! ## The printed answer -/

theorem num_lt (l : List UInt8) (h : Operand l) : num l < 100 := by
  have bound : ∀ c, isDigit c = true → c.toNat - 48 < 10 := by
    intro c hc; simp [isDigit] at hc; omega
  rcases operand_cases l h with ⟨c, hc, rfl⟩ | ⟨c, d, hc, hd, rfl⟩
  · have := bound c hc; simp [num]; omega
  · have := bound c hc; have := bound d hd; simp [num]; omega

theorem eval_range (l : List UInt8) (v : Int) (h : eval l = some v) : -99 ≤ v ∧ v ≤ 9801 := by
  obtain ⟨x, o, y, hx, hy, _, rfl⟩ := sound l v h
  have ha := num_lt x hx
  have hb := num_lt y hy
  cases o
  · simp only [Op.apply]; omega
  · simp only [Op.apply]; omega
  · have : num x * num y ≤ 99 * 99 := Nat.mul_le_mul (by omega) (by omega)
    simp only [Op.apply]; omega

def digit (n : Nat) : UInt8 := UInt8.ofNat (48 + n % 10)

/-- Decimal without leading zeros, for values below 10000. -/
def decimal (n : Nat) : List UInt8 :=
  if n < 10 then [digit n]
  else if n < 100 then [digit (n / 10), digit n]
  else if n < 1000 then [digit (n / 100), digit (n / 10), digit n]
  else [digit (n / 1000), digit (n / 100), digit (n / 10), digit n]

def body : Option Int → List UInt8
  | none => [69, 82, 82]
  | some v => if v < 0 then 45 :: decimal v.natAbs else decimal v.natAbs

/-- Bytes sent back for a non-empty line. -/
def reply (l : List UInt8) : List UInt8 := body (eval l) ++ [13, 10]

theorem digit_val (n : Nat) : (digit n).toNat - 48 = n % 10 := by
  simp [digit]; omega

/-- The digits printed for a result read back as that result. -/
theorem num_decimal (n : Nat) (h : n < 10000) : num (decimal n) = n := by
  unfold decimal
  split
  · simp [num, digit_val]; omega
  · split
    · simp [num, digit_val]; omega
    · split
      · simp [num, digit_val]; omega
      · simp [num, digit_val]; omega

end Calc
