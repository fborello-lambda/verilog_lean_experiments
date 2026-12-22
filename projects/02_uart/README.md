# 02: UART

The LEDs count in plain binary, four steps per second, and each new value is sent to the
laptop at 115200 baud, 8N1, as `NN bbbbbb` (decimal, then binary). Holding S1 (pin 4)
resets the count.

```sh
make check     # proofs, simulation, bitstream
make flash     # load into SRAM (lost at power off)
make monitor   # print and check what the board sends (Ctrl-C to stop)
```

The transmitter is `../../common/rtl/uart_tx.v`, for reuse by later projects. It only
sends; there is no receiver yet. FPGA TX is pin 17, seen as the second port of the
on-board debugger (usually `/dev/ttyUSB1`).

| Claim | Checked by | Where |
| --- | --- | --- |
| Line idles high; each of the 10 frame bits lasts `DIV` cycles; no frame is cut short | SymbiYosys k-induction, on the Verilog with `DIV=3` | `../../common/rtl/uart_tx.v` |
| Every byte can be recovered from its frame; every count from its text line | Lean 4, on the model | `lean/UartReport.lean` |
| The serial line matches the Lean model for 64 counts, with `DIV=4` | Icarus simulation | `tb/tb.v` |
| The board sends well-formed, consecutive lines | `make monitor`, 70 lines, 0 bad (2026-12-22) | `host/monitor.py` |

Not checked: the proof at the real `DIV=234`, and the baud rate other than by the laptop
decoding it.
