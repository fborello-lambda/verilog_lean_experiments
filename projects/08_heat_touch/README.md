# 08: Heat button

A finger on the FPGA package changes the die temperature, and ring oscillators change speed
with temperature. No wires and no parts: the chip is the button.

```sh
make check && make flash
make plot      # live graph; keys: + more sensitive, - less, t toggle mode, z recalibrate
```

The LEDs blink for two seconds while it takes the resting value. Then more LEDs light the
further the reading moves, and in toggle mode each touch switches them all on or off.

**Speed.** The chip is read 61 times a second, but heat crosses the plastic package slowly:
expect a response in tenths of a second to seconds, not milliseconds.

**False triggers.** Ring speed also follows supply voltage, so plugging in a charger or
drawing current elsewhere can move the reading. So can a draught.

| Claim | Checked by |
| --- | --- |
| The averaging filter cannot overflow and holds a steady input | Lean 4 |
| The Verilog filter matches the Lean model for 3000 updates | Icarus simulation |
| Warming and cooling stand-in rings light the LEDs; toggle mode works | Icarus simulation |

Not checked: how far a real finger moves the reading.
