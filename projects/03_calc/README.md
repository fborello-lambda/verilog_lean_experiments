# 03: UART calculator

Send a line such as `2+2`, `7-10` or `99*99` and the board answers with the result. Each
operand is one or two digits, the operator is `+`, `-` or `*`, and there are no spaces.
Any other non-empty line, including a three-digit operand, gets `ERR`. A line ends with CR
or LF. S1 (pin 4) resets. The LEDs show the low six bits of the last result's size (off
after `ERR`).

```sh
make check   # proofs, simulation, bitstream (about 2 minutes)
make flash   # load into SRAM (lost at power off)
make repl    # type calculations; Ctrl-D quits
```

One line at a time: wait for the answer before sending the next. A line that ends while an
answer is still being sent is dropped whole, so pasting many lines loses some answers.

| Claim | Checked by | Where |
| --- | --- | --- |
| A line gets a number exactly when it is `operand op operand`, and it is the right one | Lean 4, on the model, for lines of any length | `lean/Calc.lean`, `eval_iff` |
| Results lie in -99..9801 and their printed digits read back correctly | Lean 4, on the model | `eval_range`, `num_decimal` |
| `calc.v` answers like the model on all 36300 valid lines, all lines up to 4 characters from an 11-byte set, and 5000 pseudo-random ones | Icarus simulation | `tb/tb.v` |
| Baud error of 3%, a glitch, a bad stop bit and a break through the serial pins | Icarus simulation | `tb/tb_serial.v` |
| A byte sent by `uart_tx` comes out of `uart_rx` unchanged | SymbiYosys, bounded to 100 cycles with `DIV=4` | `../../common/formal/uart_loopback.v` |

Not checked: the Verilog is compared with the model by testing, not proved equal to it.
The serial link has no checksum, so a corrupted byte that still has a good stop bit is
taken as typed.
