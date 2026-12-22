import Std.Tactic.BVDecide

/-! The 8-byte packet sent by `common/rtl/packet.v`:
`A5, kind, index, flags, value (3 bytes, high first), checksum`. -/

namespace Packet

structure Msg where
  kind : BitVec 8
  index : BitVec 8
  flags : BitVec 8
  value : BitVec 24
deriving DecidableEq, Repr

def sum (a b c d e f : BitVec 8) : BitVec 8 := a + b + c + d + e + f

def encode (m : Msg) : List (BitVec 8) :=
  let hi := m.value.extractLsb' 16 8
  let mid := m.value.extractLsb' 8 8
  let lo := m.value.extractLsb' 0 8
  [0xA5, m.kind, m.index, m.flags, hi, mid, lo, sum m.kind m.index m.flags hi mid lo]

def decode : List (BitVec 8) → Option Msg
  | [h, k, i, f, a, b, c, s] =>
    if h = 0xA5 ∧ s = sum k i f a b c then some ⟨k, i, f, a ++ b ++ c⟩ else none
  | _ => none

theorem decode_encode (m : Msg) : decode (encode m) = some m := by
  obtain ⟨k, i, f, v⟩ := m
  have h : v.extractLsb' 16 8 ++ v.extractLsb' 8 8 ++ v.extractLsb' 0 8 = v := by bv_decide
  simp [encode, decode, h]

/-- Changing any single byte of a packet makes it invalid. -/
theorem corruption_detected (m : Msg) (n : Nat) (x : BitVec 8) (hn : n < 8)
    (hx : (encode m)[n]? ≠ some x) : decode ((encode m).set n x) = none := by
  obtain ⟨k, i, f, v⟩ := m
  simp only [encode] at hx ⊢
  generalize v.extractLsb' 16 8 = a at hx ⊢
  generalize v.extractLsb' 8 8 = b at hx ⊢
  generalize v.extractLsb' 0 8 = c at hx ⊢
  match n, hn with
  | 0, _ | 1, _ | 2, _ | 3, _ | 4, _ | 5, _ | 6, _ | 7, _ =>
    simp [sum, decode] at hx ⊢ <;> (try intro) <;> bv_decide

end Packet
