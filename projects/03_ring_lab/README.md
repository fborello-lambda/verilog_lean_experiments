# 03: Ring oscillator lab

One design, eight experiments. 16 ring oscillators sit in a 4 x 4 grid over the die, two
banks of toggling flip-flops in opposite corners act as heaters, and everything is measured
against the 27 MHz crystal and sent to the laptop.

```sh
make check               # proofs, simulation, bitstream
make flash               # load into SRAM
make lab VIEW=camera     # live picture; see the table
```

| `VIEW=` | What you see | What to try |
| --- | --- | --- |
| `speed` | MHz of each ring, and a map of fast and slow zones | Compare with another board, or after warming it |
| `thermometer` | Mean speed change over time | `H`, `J`; touch the chip; blow on it |
| `camera` | 4 x 4 heatmap of slow-down | `H`, wait, `h`, then `J` |
| `puf` | An 8-bit fingerprint from ring pairs and how stable it is | Unplug, reload, warm it: do bits flip? |
| `scope` | One ring at about 600 samples a second | `H`/`J`/`h` while watching; keys `0`-`f` pick the ring |
| `covert` | Heater sends bits, rings receive them | `--bit-seconds` in `host/lab.py`; slower is easier |
| `aging` | Appends speeds to `build/aging.csv` every minute | Compare the log ratios weeks apart |
| `trng` | Histogram and noise picture of random bytes | Watch the bias and entropy figures |

Keys in the windows: `H` heater A, `J` heater B, `h` off, `r` new reference. Button S2 (pin 3)
holds both heaters on. Add `--fake` to `host/lab.py` to try a view without the board.

**Heaters:** the design switches them off after 60 s in a row. They are flip-flops only,
with no short circuits.

**What the numbers are not.** Ring speed follows temperature *and* supply voltage; there is
no calibration to degrees. The TRNG is a demonstration, not a certified generator. PUF bits
are shown on screen and never written to disk.

| Claim | Checked by |
| --- | --- |
| Heat is never on for more than the limit in a row | SymbiYosys k-induction, `LIMIT=5` |
| A packet decodes to what was encoded; any one changed byte is rejected | Lean 4, `common/lean/Packet.lean` |
| RTL packets and the Python decoder match the Lean model (256 messages) | Simulation, `host/test_host.py` |
| Commands, counting, heater flags and packets work end to end | Icarus simulation, with stand-in oscillators |

Not checked by any of this: that the rings oscillate and the heaters warm the die. That only
shows on the board. `nextpnr` runs with loop and timing errors relaxed; `make timing` fails
on any hold violation other than the expected one at the random-bit synchronizer.
