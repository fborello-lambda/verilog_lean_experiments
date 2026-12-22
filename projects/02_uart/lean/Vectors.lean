import UartReport
open UartReport

/-- Frames for counts 1..64 (the last wraps to 0), one per line, bit 0 first on the wire. -/
def main : IO Unit := do
  for i in List.range 64 do
    for b in line (Fin.ofNat 64 (i + 1)) do
      let word := (frame b).foldr (fun bit n => 2 * n + bit.toNat) 0
      IO.println (String.ofList (Nat.toDigits 16 word))
