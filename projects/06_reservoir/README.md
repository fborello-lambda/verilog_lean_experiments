# 06: Reservoir computer

32 lookup tables wired at random with no clock, so they chase each other as fast as the
silicon allows. An input bit disturbs them; the laptop fits a linear readout on their state
and measures how much of the input's past the chip "remembers".

```sh
make check && make flash
make run       # buttons: loops / clocked, run again, next step length
```

**loops / clocked** switches to the same random wiring with a register on every node, updated
once per step. The loops run about a hundred updates during one step, so an input is scrambled
almost at once. The clocked version moves it one node per step and remembers for a few steps
more. It is digital and repeatable, and `make check` compares it with a model in Python.

Result on the board: the loops remember about one step at best, so it is a poor memory. See
[RESULTS.md](../../RESULTS.md).

This is an experiment, and it may show very little: if the loops are chaotic the state is
noise and accuracy stays near guessing for every delay. Delay 0 and 1 above chance means the
chip is computing something. Try the different step lengths.

Simulation checks only the serial protocol. The behaviour of the loops depends on the chip's
analog delays and is not modelled or proved. `gen.py` writes the random wiring
(`rtl/nodes.v`); change its seed for another circuit.

The build prints a "FAIL at 27.00 MHz" warning for the real design: the slow path runs round
the loops, which have no meaningful delay. `make check` times the clocked logic on a second
netlist with registers in place of the loops.
