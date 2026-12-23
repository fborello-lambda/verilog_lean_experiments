# Tang Nano 9K experiments

These ideas were planned, built and tried on the board in one afternoon, on 22 December 2026.
The plan is in [tang-nano-9k-ideas.pdf](tang-nano-9k-ideas.pdf)
([source](tang-nano-9k-ideas.tex)), and [RESULTS.md](RESULTS.md) says what the board showed.
Not every idea was built, and not every project has a recorded result.

Small FPGA projects for the Sipeed Tang Nano 9K, built with the open toolchain
(Yosys, nextpnr, Apicula, openFPGALoader) and checked with Lean 4 and SymbiYosys.

```sh
make setup                  # pinned toolchain into .tools/, git hooks
sudo tools/install-udev.sh  # USB access without root
cd projects/01_gray_blinky && make check && make flash
```

Needs Linux x86_64 with `curl`, `git` and [uv](https://docs.astral.sh/uv/). Everything
else is downloaded into `.tools/` (several GB) and checked against pinned SHA-256 sums,
except the Lean toolchain, which `elan` downloads itself. `make clean` removes build
output; `make distclean` also removes `.tools/`.

What has been seen working on the board, and what is left, is in [RESULTS.md](RESULTS.md).

Inside a project, `make help` lists the targets, including `view`, `gui` and `wave`.

## Projects

| Project | What you see | Run after `make flash` |
| --- | --- | --- |
| `01_gray_blinky` | Gray code on the LEDs | |
| `02_uart` | The count on the serial port | `make monitor` |
| `03_calc` | A calculator over serial | `make repl` |
| `03_ring_lab` | Ring oscillators: thermometer, thermal camera, speed map, PUF, TRNG, droop scope, covert channel, aging | `make lab VIEW=camera` |
| `04_snn` | 64 spiking neurons, live raster | `make raster` |
| `05_stochastic` | Multiplication with random bit streams | `make plot` |
| `06_reservoir` | Unclocked random logic as a reservoir computer | `make run` |
| `07_touch` | Touch and proximity on a header pin | `make plot` |
| `08_heat_touch` | The chip itself as a button, by temperature | `make plot` |
| `09_mandelbrot` | The Mandelbrot set, computed on the chip, with zoom | `make explore` |

Not built yet, from the idea list: metastability, time-to-digital converter, overclock margin
map, fault and side-channel labs, trojan detector, infusion pump controller, ML-KEM NTT.

Only one program can use the serial port: close the viewer of one project before flashing
the next.

## Placement maps

Where the tools put each design on the chip, one square per logic tile, coloured by module.
Redraw one with `make placement` inside the project after changing it.

[01](projects/01_gray_blinky/placement.png) ·
[02](projects/02_uart/placement.png) ·
[03 calc](projects/03_calc/placement.png) ·
[03 ring lab](projects/03_ring_lab/placement.png) ·
[04](projects/04_snn/placement.png) ·
[05](projects/05_stochastic/placement.png) ·
[06](projects/06_reservoir/placement.png) ·
[07](projects/07_touch/placement.png) ·
[08](projects/08_heat_touch/placement.png) ·
[09](projects/09_mandelbrot/placement.png)

## Layout

| Path | Contents |
| --- | --- |
| `common/` | Reusable Verilog, board constraints, formal jobs, shared make rules |
| `projects/NN_name/` | One self-contained experiment each |
| `tools/` | Setup scripts |
| `tests/` | Tests for the git hooks |
| `tang-nano-9k-ideas.*` | The idea list the session started from |

Conventions for people and agents are in [AGENTS.md](AGENTS.md).
