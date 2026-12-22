# 05: Stochastic computing

A number is a stream of random bits, and one AND gate multiplies two of them. The plot shows
the answer getting better as the stream gets longer, and going wrong when both streams use
the same randomness (the AND then gives the smaller number).

```sh
make check && make flash
make plot      # sliders for A and B, a box for shared randomness
```

| Claim | Checked by |
| --- | --- |
| Over all pairs of random bytes exactly `A * B` pairs give a one | Lean 4 |
| With a shared byte the AND computes `min(A, B)` | Lean 4 |
| The generator never merges two states or falls into zero | Lean 4 (`bv_decide`) |
| The Verilog counts match the Lean model; a full period gives `A * B - 1` | Icarus simulation |

The `- 1` is the all-zero state, which the generator never visits. Its full period of 65535
is confirmed by that exact count in simulation, not proved in Lean.
