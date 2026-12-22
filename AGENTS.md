# Agent and contributor guide

FPGA experiments on a Sipeed Tang Nano 9K (GW1NR-LV9QN88PC6/I5, 27 MHz crystal,
8640 LUT4, 6480 FF, 26 BRAM, 20 multipliers, no external sensors). `CLAUDE.md` is a
symlink to this file; edit this one.

Hardware status is in `RESULTS.md`; update it when something is seen on the board.

## Layout

- `common/rtl/` reusable modules, one per file, file named after the module
- `common/boards/tangnano9k.cst` the only pin file; add pins here
- `common/formal/` SymbiYosys jobs for common modules
- `common/mk/project.mk` shared build rules
- `projects/NN_name/` `rtl/`, `tb/`, `lean/`, `Makefile`, `README.md`

## Commands

Run inside a project: `make check` (proofs, simulation, bitstream), `make flash`
(SRAM), `make flash-persist` (SPI flash), `make view` / `gui` / `wave` (pictures,
place-and-route window, waveforms), `make clean`. From the root: `make setup`,
`make check` (hooks and all projects), `make distclean`, `tests/hooks.sh` after touching
`.githooks/`. Tools live in `.tools/`; versions are pinned in `tools/setup.sh`.

## How to work

- Grow in small steps. Each project runs on the board before the next one starts.
- A project is done when `make check` passes and it has been seen working on hardware.
  Say which of the two you verified.
- State claims precisely in the project README: what Lean proves about a model, what
  SymbiYosys proves about the Verilog, what simulation samples, what only the board shows.
- A Lean model must be tied to the RTL, for example by generating the testbench
  vectors from it (see `projects/01_gray_blinky`).
- No `sorry`, no new axioms, no weakened assertions to make a check pass.
- After writing a check, break the design once and confirm the check fails.
- Move a module to `common/` when a second project needs it, or when it is clearly
  generic. Changing a common module means re-running `make check` in every user of it.

## Verilog

- Verilog-2001 style plus `` `ifdef FORMAL `` assertions; `` `default_nettype none `` on top.
- One clock domain unless the project is about crossing them; synchronize every
  asynchronous input (`sync2`) and never send a multi-bit bus through it.
- Non-blocking assignments in clocked blocks. Give registers initial values.
- LEDs and buttons are active low; suffix such signals `_n`.
- Meet timing at 27 MHz; read `build/nextpnr.log` and `build/yosys.log` warnings.
- Ring oscillators need instantiated LUT primitives with `keep`; confirm in the
  netlist that the loop survived.

## Tool limits

- Ring oscillators and other loops: `PNR_EXTRA := --ignore-loops --timing-allow-fail`, then
  check the timing log so only the expected violations are accepted (see `03_ring_lab`).
- `nextpnr --gui` crashes on loading a routed design; `make gui` starts unplaced.

## Hardware safety

- Never flash SPI flash (`flash-persist`) without being asked; SRAM loads are free.
- The serial port must be closed while programming.
- Start heater or power-load blocks small and add a way to switch them off.

## Git

- Conventional Commits: `type(scope): subject`, at most 72 characters. Types: feat,
  fix, docs, style, refactor, perf, test, build, ci, chore, revert. Scopes: `common`,
  a project name such as `blinky`, `hooks`, `tools`.
- One logical change per commit. Commit only when `make check` passes.
- Hooks block secrets, email addresses, home-directory paths, files over 1 MiB and the
  terms in `.githooks/denylist.local`. Never bypass them with `--no-verify`; fix the
  content or discuss the rule.
- Never commit build output, `.env` files, serial captures with identifying data, or a
  chip's PUF bits or keys.
