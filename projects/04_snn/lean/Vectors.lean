import Snn

/-- Prints 600 ticks as `stimulus inhibit fired` (two 64-bit hex words and one digit). -/
def hex (w n : Nat) : String :=
  String.ofList ((List.range w).reverse.map fun i => Nat.digitChar (n / 16 ^ i % 16))

def main : IO Unit := do
  let mut net := Snn.initial
  let mut seed := 12345
  for t in [0:600] do
    seed := (seed * 1103515245 + 12345) % 2 ^ 31
    let r := seed / 65536
    -- mostly quiet; sometimes one neuron, now and then eight at once
    let stim : Nat :=
      if t % 97 = 50 then 0x0101010101010101 <<< (r % 8)
      else if r % 11 = 0 then 2 ^ (r / 16 % 64) else 0
    let inhibit := t < 300 || t ≥ 450
    let (next, fired) := Snn.step net (fun i => stim.testBit i) inhibit
    net := next
    let word := fired.foldl (fun w i => w ||| 2 ^ i) 0
    IO.println s!"{hex 16 stim}{if inhibit then 1 else 0}{hex 16 word}"
