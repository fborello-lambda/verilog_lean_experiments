import Mandel
open Mandel

def hex (digits : Nat) (v : Int) : String :=
  let n := (v % (16 ^ digits : Nat)).toNat
  let s := String.ofList (Nat.toDigits 16 n)
  String.ofList (List.replicate (digits - s.length) '0') ++ s

def rand (s : Nat) : Nat := (s * 1103515245 + 12345) % 2 ^ 31

/-- Points as `cx[7] cy[7] maxit[2] count[2]` in hex. -/
def points : List (Int × Int × Nat) := Id.run do
  let edge : List Int :=
    [0, 1, -1, 2 ^ 24, -(2 ^ 24), 2 ^ 25, -(2 ^ 25), 2 ^ 25 + 1, -(2 ^ 26), 2 ^ 27 - 1,
     -(2 ^ 27 - 1), 4194304, -12500000]
  let mut out := []
  for x in edge do
    for y in edge do
      out := (x, y, 40) :: out
  let mut s := 7
  -- random points over the interesting part of the plane, and near the boundary
  for i in [0:600] do
    s := rand s
    let x : Int := (s / 16 % (3 * 2 ^ 24) : Nat) - 2 * 2 ^ 24
    s := rand s
    let y : Int := (s / 16 % (3 * 2 ^ 23) : Nat) - 3 * 2 ^ 22
    out := (x, y, if i % 50 == 0 then 255 else if i % 7 == 0 then i % 3 else 60) :: out
  return out

def main : IO Unit :=
  for (x, y, m) in points do
    IO.println (hex 7 x ++ hex 7 y ++ hex 2 m ++ hex 2 (count x y m))
