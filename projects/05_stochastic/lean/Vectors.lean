import Stoch

/-- For several inputs, the running count at each reported length, one per line:
`a b correlated index count`. -/
def cases : List (Nat × Nat × Bool) :=
  [(0, 200, false), (255, 255, false), (128, 128, false), (128, 128, true),
   (37, 211, false), (37, 211, true), (1, 1, false), (200, 100, false)]

def hex (w n : Nat) : String :=
  String.ofList ((List.range w).reverse.map fun i => Nat.digitChar (n / 16 ^ i % 16))

def main : IO Unit := do
  for (a, b, c) in cases do
    let mut s : BitVec 16 := 0xACE1
    let mut ones := 0
    for i in [1:65536] do
      if Stoch.bit a b c s then ones := ones + 1
      s := Stoch.leap s
      for k in [4:16] do
        if i = 2 ^ k then IO.println (hex 2 a ++ hex 2 b ++ hex 1 c.toNat ++ hex 2 k ++ hex 5 ones)
    IO.println (hex 2 a ++ hex 2 b ++ hex 1 c.toNat ++ hex 2 16 ++ hex 5 ones)
