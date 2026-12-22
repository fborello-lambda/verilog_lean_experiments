# Tang Nano 9K experiments

Small FPGA projects for the Sipeed Tang Nano 9K, built with the open toolchain
(Yosys, nextpnr, Apicula, openFPGALoader) and checked with Lean 4 and SymbiYosys.

```sh
tools/setup.sh              # toolchain, Python env, git hooks
sudo tools/install-udev.sh  # USB access without root
cd projects/01_gray_blinky && make check && make flash
```

| Path | Contents |
| --- | --- |
| `common/` | Reusable Verilog, board constraints, formal jobs, shared make rules |
| `projects/NN_name/` | One self-contained experiment each |
| `tools/` | Setup scripts |
| `tests/` | Tests for the git hooks |

Conventions for people and agents are in [AGENTS.md](AGENTS.md).
