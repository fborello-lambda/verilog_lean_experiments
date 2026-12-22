# 01: Gray blinky

The six LEDs count in Gray code, four steps per second, so exactly one LED changes
per step. Holding the button on pin 4 resets the count.

```sh
make check   # proofs, simulation, bitstream
make flash   # load into SRAM (lost at power off)
```

| Claim | Checked by | Where |
| --- | --- | --- |
| Each step flips one bit; no pattern repeats in 64 steps | Lean 4 (`bv_decide`), on the model | `lean/GrayBlinky.lean` |
| The RTL counter flips one bit per enabled step, holds otherwise, resets to 0 | SymbiYosys k-induction, on the Verilog | `../../common/rtl/gray_counter.v` |
| The LEDs follow the Lean model for two periods | Icarus simulation | `tb/tb.v` |

On the board (2026-12-22): one LED changes per step, the pattern repeats as described and
S1 resets it. That was checked by eye, not measured.
