import Std.Tactic.BVDecide

/-!
Model of `common/rtl/gray_counter.v` at WIDTH = 6.
`Vectors.lean` prints `gray` so the simulation can compare the RTL with this model.
-/

namespace GrayBlinky

/-- Gray code of a binary count: `next ^ (next >> 1)` in the RTL. -/
def gray (n : BitVec 6) : BitVec 6 := n ^^^ (n >>> 1)

/-- Each step, including the wrap from 63 to 0, changes exactly one LED. -/
theorem step_flips_one_bit (n : BitVec 6) :
    gray n ^^^ gray (n + 1) ≠ 0 ∧
    (gray n ^^^ gray (n + 1)) &&& ((gray n ^^^ gray (n + 1)) - 1) = 0 := by
  unfold gray
  bv_decide

/-- No LED pattern repeats within one period of 64 steps. -/
theorem gray_injective (a b : BitVec 6) (h : gray a = gray b) : a = b := by
  unfold gray at h
  bv_decide

end GrayBlinky
