/-!
Model of what `rtl/report.v` and `common/rtl/uart_tx.v` put on the wire.
`Vectors.lean` prints the frames so the simulation can compare the RTL with this model.
-/

namespace UartReport

/-- One 8N1 frame in wire order: start bit, data LSB first, stop bit. -/
def frame (b : BitVec 8) : List Bool :=
  false :: (List.range 8).map b.getLsbD ++ [true]

/-- What a receiver recovers from a frame. -/
def deframe : List Bool → Option (BitVec 8)
  | [false, b0, b1, b2, b3, b4, b5, b6, b7, true] =>
    some (BitVec.ofNat 8 ([b0, b1, b2, b3, b4, b5, b6, b7].foldr (fun b n => 2 * n + b.toNat) 0))
  | _ => none

def digit (d : Nat) : BitVec 8 := BitVec.ofNat 8 (48 + d)

/-- The text line for one count: "NN bbbbbb\r\n". -/
def line (n : Fin 64) : List (BitVec 8) :=
  [digit (n.val / 10), digit (n.val % 10), 32] ++
  [5, 4, 3, 2, 1, 0].map (fun i => digit (n.val.testBit i).toNat) ++
  [13, 10]

/-- The laptop's reading of a line: the decimal field, accepted only if the whole line matches. -/
def parse (l : List (BitVec 8)) : Option (Fin 64) :=
  match l with
  | t :: o :: _ =>
    let v := (t.toNat - 48) * 10 + (o.toNat - 48)
    if h : v < 64 then (if l = line ⟨v, h⟩ then some ⟨v, h⟩ else none) else none
  | _ => none

/-- Every byte survives framing. -/
theorem deframe_frame : ∀ n : Fin 256, deframe (frame (BitVec.ofNat 8 n.val)) = some (BitVec.ofNat 8 n.val) := by
  decide +kernel

/-- Every count can be read back from its line, so no two counts print the same. -/
theorem parse_line : ∀ n : Fin 64, parse (line n) = some n := by
  decide +kernel

end UartReport
