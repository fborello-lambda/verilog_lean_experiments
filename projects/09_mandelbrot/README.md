# 09: Mandelbrot set

The board computes the set and sends it row by row; the laptop colours it.

```sh
make check && make flash
make explore
```

| Input | Effect |
| --- | --- |
| Left click / right click | Zoom in on that point / zoom out |
| Arrows | Move |
| `+` / `-` | Iteration limit, more or less |
| `a` | Start or stop an automatic dive |
| `r` | Whole set again |

160 x 120 points in signed Q4.24 fixed point, on one core with three two-bits-per-cycle
multipliers built from LUTs (`rtl/mul.v`). A picture takes at least 1.7 s, the time the
serial line needs; high iteration limits inside the set take longer. Below a pixel step of
2^-24 the numbers run out, at a zoom of a few hundred thousand.

| Claim | Checked by |
| --- | --- |
| Counts never pass the limit, and fit in a pixel byte | Lean 4 |
| While a point has not escaped, the next step cannot overflow | Lean 4 |
| The multiplier is exact (at 6 bits; the same code runs at 28) | SymbiYosys |
| The core matches the Lean model on 769 points | Icarus simulation |
| The serial pictures match the core, and bad commands are ignored | Icarus simulation |
| The viewer's `--fake` arithmetic matches the Lean model | the same 769 points |

The fixed-point picture is not the exact Mandelbrot set: products are cut to 24 fraction
bits, so points near the edge can differ from a higher-precision render.
