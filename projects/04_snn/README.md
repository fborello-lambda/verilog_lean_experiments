# 04: Spiking neural network

64 leaky integrate-and-fire neurons on a ring, updated 30 times a second. Spikes go into a
queue and are delivered to the four nearest neurons. The laptop draws a live spike raster.

```sh
make check && make flash
make raster      # keys: 0-9 a-f poke a neuron, n noise, i inhibition, z reset, q quit
```

With inhibition on, poking a neuron sends a wave one way round the ring. With it off (`i`),
waves go both ways. The LEDs show noise, inhibition and which quarter of the ring is firing.

| Claim | Checked by |
| --- | --- |
| A membrane stays between 0 and the threshold; no neuron fires two ticks in a row | Lean 4, on the model (`lean/Snn.lean`) |
| The spike queue never holds more than 64 entries or reads past its end | SymbiYosys, on the Verilog (`../../common/formal/snn.sby`) |
| The network fires the same neurons as the Lean model for 600 ticks | Icarus simulation |

The link to the model is by simulation, not by proof. There is no learning: the weights are
fixed.
