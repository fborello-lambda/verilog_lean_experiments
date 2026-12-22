# Tang Nano 9K experiments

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

Inside a project, `make help` lists the targets, including `view`, `gui` and `wave`.

| Path | Contents |
| --- | --- |
| `common/` | Reusable Verilog, board constraints, formal jobs, shared make rules |
| `projects/NN_name/` | One self-contained experiment each |
| `tools/` | Setup scripts |
| `tests/` | Tests for the git hooks |

Conventions for people and agents are in [AGENTS.md](AGENTS.md).
