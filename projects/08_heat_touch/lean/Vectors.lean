import Filter

/-- 3000 updates with `p = 8` from a settled start; each line is input (5 hex) and average. -/
def main : IO Unit := do
  let hex (n : Nat) := String.ofList ((List.range 5).map fun i =>
    Nat.digitChar ((n >>> (4 * (4 - i))) % 16))
  let mut seed : Nat := 1
  let mut acc : Nat := 500000 * 8
  for i in List.range 3000 do
    seed := (seed * 1103515245 + 12345) % 2147483648
    let x := if i % 500 < 250 then seed % 1048576 else 700000 + seed % 1000
    acc := Filter.step 8 acc x
    IO.println (hex x ++ hex (acc / 8))
