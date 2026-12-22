#!/usr/bin/env python3
"""Scrolling spike raster of the network on the board. Keys are sent straight to it."""
import argparse
import sys
import time
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.animation import FuncAnimation

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))
from packet import Decoder  # noqa: E402

TICKS = 300


class Raster:
    def __init__(self) -> None:
        self.grid = np.zeros((64, TICKS))
        self.parts: dict[int, int] = {}
        self.spikes = 0

    def add(self, m) -> None:
        if m.kind != 4:
            return
        if m.index == 0:
            self.parts = {}
        self.parts[m.index] = m.value
        if m.index == 2 and len(self.parts) == 3:
            word = self.parts[0] | self.parts[1] << 24 | self.parts[2] << 48
            column = np.array([(word >> i) & 1 for i in range(64)])
            self.grid = np.roll(self.grid, -1, axis=1)
            self.grid[:, -1] = column
            self.spikes += int(column.sum())


def fake_words(t: int) -> list:
    from packet import Msg
    word = 1 << (t % 64) | 1 << ((t + 30) % 64)
    return [Msg(4, i, t % 256, (word >> (24 * i)) & 0xFFFFFF) for i in range(3)]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port")
    parser.add_argument("--fake", action="store_true", help="made-up data, no board needed")
    parser.add_argument("--save", help="run for --seconds, write one picture and exit")
    parser.add_argument("--seconds", type=float, default=5.0)
    opts = parser.parse_args()

    port, decoder, raster = None, Decoder(), Raster()
    if not opts.fake:
        from serialport import DEFAULT_PORT, open_port
        port = open_port(opts.port or DEFAULT_PORT)
        port.timeout = 0
        port.reset_input_buffer()

    plt.rcParams["keymap.fullscreen"] = []
    plt.rcParams["keymap.grid"] = []
    fig, ax = plt.subplots(figsize=(11, 6), layout="constrained")
    image = ax.imshow(raster.grid, aspect="auto", cmap="magma", vmin=0, vmax=1,
                      interpolation="nearest", origin="lower")
    ax.set_xlabel("tick (newest on the right)")
    ax.set_ylabel("neuron")
    count = [0]

    def poll() -> None:
        if port:
            for m in decoder.feed(port.read(65536)):
                raster.add(m)
        else:
            for _ in range(3):
                count[0] += 1
                for m in fake_words(count[0]):
                    raster.add(m)

    def draw(_=None) -> None:
        poll()
        image.set_data(raster.grid)
        ax.set_title(f"64 neurons, {raster.spikes} spikes. Keys: 0-9 a-f poke, n noise, "
                     "i inhibition, z reset, q quit", fontsize=9)

    if opts.save:
        if port:
            port.write(b"5")
        end = time.monotonic() + opts.seconds
        while time.monotonic() < end:
            poll()
            time.sleep(0.05)
        draw()
        fig.savefig(opts.save, dpi=100)
        return

    def key(event) -> None:
        k = event.key or ""
        if port and len(k) == 1 and k in "0123456789abcdefniz":
            port.write(k.encode())

    fig.canvas.mpl_connect("key_press_event", key)
    animation = FuncAnimation(fig, draw, interval=50, cache_frame_data=False)
    plt.show()
    del animation


if __name__ == "__main__":
    main()
