import Packet

/-- Prints the packets the testbench sends, as `kkiiffvvvvvv packet` hex lines. -/
def hex (w n : Nat) : String :=
  String.ofList ((List.range w).reverse.map fun i => Nat.digitChar (n / 16 ^ i % 16))

def main : IO Unit := do
  for i in [0:256] do
    let m : Packet.Msg :=
      ⟨.ofNat 8 (i * 7 + 1), .ofNat 8 i, .ofNat 8 (255 - i), .ofNat 24 (i * 65793 + i * i)⟩
    let bytes := String.join ((Packet.encode m).map fun b => hex 2 b.toNat)
    IO.println s!"{hex 2 m.kind.toNat}{hex 2 m.index.toNat}{hex 2 m.flags.toNat}{hex 6 m.value.toNat}{bytes}"
