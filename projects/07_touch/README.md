# 07: Capacitive touch and proximity

Pin 25 oscillates through its internal pull-up. A finger adds capacitance and slows it, and
the LEDs show how much. No extra parts are needed.

```sh
make check && make flash
make plot      # live graph; keys: + more sensitive, - less, t toggle mode, z recalibrate
```

Touch the bare header pin 25, or connect a jumper wire from it to a few centimetres of foil.
Keep your hand away while it calibrates (after loading, S1, or `z`). In toggle mode each
touch switches the LEDs on or off.

Touch should be easy to detect. Proximity is the uncertain part: expect millimetres to a few
centimetres with foil, less with a bare pin. Mains hum, the USB cable and whether the laptop
is charging all change the reading. Do not touch the pin after rubbing up a static charge.

| Claim | Checked by |
| --- | --- |
| A nearer finger never lights fewer LEDs; none light unless the oscillator slowed | Lean 4 |
| The Verilog lights the same number as the Lean model for 2000 readings | Icarus simulation |
| Touch, release and toggle behave with a modelled pad | Icarus simulation |

Not checked: how much a real finger changes the reading.
