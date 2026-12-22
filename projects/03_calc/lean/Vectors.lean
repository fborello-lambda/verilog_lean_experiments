import Calc
open Calc

/-! Test lines and the answers the model gives, as two hex byte streams for `tb/tb.v`. -/

def ascii (s : String) : List UInt8 := s.toUTF8.toList

def operands : List (List UInt8) :=
  (List.range 10).map (fun n => ascii (toString n)) ++
  (List.range 100).map (fun n => ascii (if n < 10 then s!"0{n}" else toString n))

def valid : List (List UInt8) :=
  operands.flatMap fun x => [Op.add, .sub, .mul].flatMap fun o =>
    operands.map fun y => x ++ o.byte :: y

def alphabet : List UInt8 := ascii "059+-*x ." ++ [0, 255]

def upTo : Nat → List (List UInt8)
  | 0 => [[]]
  | n + 1 => [] :: alphabet.flatMap fun c => (upTo n).map (c :: ·)

/-- Pseudo-random lines of length 1..12, mostly made of digits and operators. -/
def random (count : Nat) : List (List UInt8) := Id.run do
  let pool := ascii "0123456789012345678901234567+-*+-* x/="
  let mut seed := 1
  let mut out := []
  for _ in [0:count] do
    seed := (seed * 1103515245 + 12345) % 2147483648
    let len := 1 + seed / 65536 % 12
    let mut l := []
    for _ in [0:len] do
      seed := (seed * 1103515245 + 12345) % 2147483648
      l := pool[seed / 65536 % pool.length]! :: l
    out := l :: out
  return out

def hex (b : UInt8) : String := String.ofList (Nat.toDigits 16 b.toNat)

def main (args : List String) : IO Unit := do
  let lines := valid ++ upTo 4 ++ random 5000
  let stim ← IO.FS.Handle.mk args[0]! .write
  let expected ← IO.FS.Handle.mk args[1]! .write
  let mut i := 0
  for l in lines do
    -- Alternate the line ending: LF, CR, CRLF (the second byte is an empty line).
    let ending : List UInt8 := if i % 3 = 0 then [10] else if i % 3 = 1 then [13] else [13, 10]
    for b in l ++ ending do stim.putStrLn (hex b)
    unless l.isEmpty do
      for b in reply l do expected.putStrLn (hex b)
    i := i + 1
