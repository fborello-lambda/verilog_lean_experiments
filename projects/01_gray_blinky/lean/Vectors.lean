import GrayBlinky

/-- Two periods of expected LED values, one hex number per line. -/
def main : IO Unit := do
  for i in List.range 128 do
    let v := (GrayBlinky.gray (BitVec.ofNat 6 i)).toNat
    IO.println (String.ofList (Nat.toDigits 16 v))
