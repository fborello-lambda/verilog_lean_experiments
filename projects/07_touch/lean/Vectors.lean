import Touch

def hex (w n : Nat) : String :=
  String.ofList ((List.range w).reverse.map fun i => Nat.digitChar (n / 16 ^ i % 16))

/-- 2000 lines of `baseline count sens level`. -/
def main : IO Unit := do
  let mut seed := 7
  let next := fun s => (s * 1103515245 + 12345) % 2 ^ 31
  for i in [0:2000] do
    seed := next seed
    let b := seed / 128 % 2 ^ 20
    seed := next seed
    let s := 3 + seed / 65536 % 9
    seed := next seed
    -- half of the readings sit close to the baseline, where the LEDs change
    let c := if i % 2 = 0 then seed / 128 % 2 ^ 20 else b - (seed / 65536 % 8) * (b >>> s) - i % 3
    IO.println (hex 5 b ++ hex 5 c ++ hex 1 s ++ hex 1 (Touch.level b c s))
