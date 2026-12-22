# Results, 22 December 2026

What was built in the first session and what the board has shown. All projects pass
`make check`, which covers proofs and simulation, not the physics of the chip.

## Status on hardware

| Project | On the board |
| --- | --- |
| `01_gray_blinky` | Works: LED sequence checked by eye |
| `02_uart` | Works: 70 lines received, none bad |
| `03_calc` | Run, no result written down |
| `03_ring_lab` | Tried, no measurements written down |
| `04_snn` | Tried, no result written down |
| `05_stochastic` | Viewer opened, no result written down |
| `06_reservoir` | Loop mode measured (below); clocked mode not reported |
| `07_touch` | Not reported |
| `08_heat_touch` | Run, no result written down |
| `09_mandelbrot` | Run, no result written down |

## Reservoir computer

The free-running loops recall the current input bit, and at best one step back. From two
steps on the readout is at chance (0.5).

| Cycles a step | delay 0 | delay 1 | delay 2 |
| --- | --- | --- | --- |
| 4 | 0.92 | 0.67 | 0.50 |
| 16 | 0.98 | 0.55 | 0.49 |

One run each, scored on about 300 unseen steps, so differences near 0.05 are noise. The
likely reason is that the loops change far faster than the input arrives, which scrambles
old bits; that was not measured directly. The clocked mode, computed on the laptop with the
same wiring, scores 0.83, 0.75, 0.69, 0.68, 0.63 for delays 0 to 4.

Conclusion: as a memory, this reservoir is poor.

## To do next

- Record results for the projects above, starting with the ring speed view
  (`make lab VIEW=speed`), then the heat button and pin touch.
- Reservoir, only if wanted: slower loops (LUT chains on each link), or clocked wiring that
  passes bits along.
- Ideas not built: metastability, time-to-digital converter, overclock margin map, fault and
  side-channel labs, trojan detector, infusion pump controller, ML-KEM NTT.
