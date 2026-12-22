/-! Model of the spiking network in `rtl/snn.v`: 64 leaky integrate-and-fire neurons on a ring. -/

namespace Snn

def threshold : Int := 100
def stimulus : Int := 200

structure Neuron where
  v : Int := 0       -- membrane, 0 .. 255
  rest : Nat := 0    -- refractory ticks left
  input : Int := 0   -- synaptic input collected for the next tick, -255 .. 255

def clamp (lo hi x : Int) : Int := max lo (min hi x)

/-- One tick of one neuron: leak a quarter, add input, fire at the threshold. -/
def update (n : Neuron) (stim : Bool) : Neuron × Bool :=
  if n.rest > 0 then (⟨0, n.rest - 1, 0⟩, false)
  else
    let x := clamp 0 255 (n.v - n.v / 4 + n.input + if stim then stimulus else 0)
    if x ≥ threshold then (⟨0, 2, 0⟩, true) else (⟨x, 0, 0⟩, false)

/-- Where a spike of neuron `j` goes. With inhibition, activity can only travel forward. -/
def targets (j : Nat) (inhibit : Bool) : List (Nat × Int) :=
  let back1 : Int := if inhibit then -80 else 120
  let back2 : Int := if inhibit then -80 else 40
  [((j + 1) % 64, 120), ((j + 2) % 64, 40), ((j + 63) % 64, back1), ((j + 62) % 64, back2)]

def deliver (net : Array Neuron) (j : Nat) (inhibit : Bool) : Array Neuron :=
  (targets j inhibit).foldl (init := net) fun net (t, w) =>
    net.modify t fun n => { n with input := clamp (-255) 255 (n.input + w) }

/-- One network tick: update every neuron, then deliver the spikes in order. -/
def step (net : Array Neuron) (stim : Nat → Bool) (inhibit : Bool) :
    Array Neuron × List Nat :=
  let out := net.mapIdx fun i n => update n (stim i)
  let fired := (List.range out.size).filter fun i => (out.map Prod.snd)[i]?.getD false
  (fired.foldl (fun net j => deliver net j inhibit) (out.map Prod.fst), fired)

def initial : Array Neuron := Array.replicate 64 {}

/-- After any tick a membrane is in range and below the threshold, whatever came in. -/
theorem update_bounded (n : Neuron) (stim : Bool) :
    0 ≤ (update n stim).1.v ∧ (update n stim).1.v < threshold := by
  unfold update
  split
  · simp [threshold]
  · simp only [clamp]
    split <;> split <;> simp only [threshold] at * <;> omega

/-- Firing leaves the neuron resting. -/
theorem fire_rests (n : Neuron) (s : Bool) (h : (update n s).2 = true) :
    (update n s).1.rest = 2 := by
  by_cases hr : n.rest > 0
  · simp [update, hr] at h
  · simp only [update, hr, if_false] at h ⊢
    by_cases hx : clamp 0 255 (n.v - n.v / 4 + n.input + if s then stimulus else 0) ≥ threshold
    · rw [if_pos hx]
    · rw [if_neg hx] at h; cases h

/-- A resting neuron cannot fire, so none fires on two ticks in a row. -/
theorem no_double_fire (n : Neuron) (s₁ s₂ : Bool) (h : (update n s₁).2 = true) :
    (update (update n s₁).1 s₂).2 = false := by
  have hr : (update n s₁).1.rest > 0 := by rw [fire_rests n s₁ h]; decide
  generalize (update n s₁).1 = m at hr ⊢
  simp [update, hr]

end Snn
