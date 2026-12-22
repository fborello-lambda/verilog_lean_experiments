#!/usr/bin/env python3
"""Uses the chip's unclocked logic as a reservoir computer: fit a linear readout on its
state and see how much of the input's past it can recover."""
import argparse
import re
import sys
import time
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.widgets import Button

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))
from packet import Decoder  # noqa: E402

STEPS, SPEEDS = 1024, (2, 4, 16, 64)
DELAYS = range(0, 12)
NODES_V = Path(__file__).resolve().parents[1] / "rtl/nodes.v"


def model(u: np.ndarray) -> np.ndarray:
    """What the clocked mode must compute, from the tables in rtl/nodes.v."""
    text = NODES_V.read_text().split("module nodes_step")[1]
    tables = {int(n): int(v, 16) for n, v in re.findall(r"T(\d+) = 16'h(\w+);", text)}
    wires = re.findall(r"next\[(\d+)\] = T\d+\[\{(u|1'b1), f\[(\d+)\], f\[(\d+)\], f\[(\d+)\]\}\]", text)
    f, states = [0] * 32, []
    for bit in u:
        new = [0] * 32
        for n, third, i2, i1, i0 in wires:
            top = int(bit) if third == "u" else 1
            new[int(n)] = tables[int(n)] >> (top << 3 | f[int(i2)] << 2 | f[int(i1)] << 1 | f[int(i0)]) & 1
        f = new
        states.append(f)
    return np.array(states, dtype=float)


def check(path: str) -> None:
    """Compare a clocked run dumped by the testbench (one hex word {u, state} a line)."""
    words = [int(line, 16) for line in Path(path).read_text().split()]
    u = np.array([w >> 32 for w in words])
    got = np.array([[(w >> i) & 1 for i in range(32)] for w in words], dtype=float)
    if len(words) != STEPS or not np.array_equal(got, model(u)):
        sys.exit("FAIL: the clocked nodes differ from the Python model")
    print(f"PASS: {len(words)} clocked steps match the Python model")


def capture(port) -> tuple[np.ndarray, np.ndarray, int, int]:
    """Run once and return (inputs, states, clock cycles per step, clocked mode)."""
    decoder, low, inputs, states, speed = Decoder(), None, [], [], 1
    clocked = 0
    port.reset_input_buffer()
    port.write(b"g")
    end = time.monotonic() + 6
    while len(states) < STEPS and time.monotonic() < end:
        for m in decoder.feed(port.read(4096)):
            if m.kind != 6:
                continue
            if m.index == 0:
                low = m
            elif low is not None:
                value = low.value | (m.value & 0xFF) << 24
                inputs.append(low.flags & 1)
                states.append([(value >> i) & 1 for i in range(32)])
                speed, clocked, low = low.flags >> 1 & 3, low.flags >> 3 & 1, None
    if len(states) < STEPS * 9 // 10:
        sys.exit(f"only {len(states)} of {STEPS} steps arrived: is the design loaded?")
    return np.array(inputs), np.array(states, dtype=float), SPEEDS[speed], clocked


def fake(clocked: int = 0) -> tuple[np.ndarray, np.ndarray, int, int]:
    rng = np.random.default_rng(1)
    u = rng.integers(0, 2, STEPS)
    if clocked:
        return u, model(u), 4, 1
    states = rng.integers(0, 2, (STEPS, 32)).astype(float)
    for d in range(3):
        noisy = rng.random(STEPS) < 0.1 * (d + 1)
        states[:, d] = np.roll(u, d) ^ noisy
    return u, states, 4, 0


def accuracy(features: np.ndarray, target: np.ndarray) -> float:
    """Ridge regression on the first 70 %, accuracy on the rest."""
    x = np.column_stack([features, np.ones(len(features))])
    cut = len(x) * 7 // 10
    w = np.linalg.solve(x[:cut].T @ x[:cut] + 0.1 * np.eye(x.shape[1]),
                        x[:cut].T @ (2 * target[:cut] - 1))
    return float(np.mean((x[cut:] @ w > 0) == target[cut:]))


def score(u: np.ndarray, states: np.ndarray):
    skip = 16
    recall = [accuracy(states[skip:], np.roll(u, d)[skip:]) for d in DELAYS]
    xor = [accuracy(states[skip:], (np.roll(u, d) ^ np.roll(u, d + 1))[skip:]) for d in DELAYS]
    return recall, xor


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port")
    parser.add_argument("--fake", action="store_true", help="made-up data, no board needed")
    parser.add_argument("--save", help="write one picture and exit")
    parser.add_argument("--clocked", action="store_true", help="with --fake: start clocked")
    parser.add_argument("--check", help="compare a testbench dump with the model and exit")
    opts = parser.parse_args()
    if opts.check:
        check(opts.check)
        return
    mode = [int(opts.clocked)]
    port = None
    if not opts.fake:
        from serialport import DEFAULT_PORT, open_port
        port = open_port(opts.port or DEFAULT_PORT)
        port.timeout = 0.05

    fig, (raster_ax, score_ax) = plt.subplots(2, 1, figsize=(10, 7))
    fig.subplots_adjust(bottom=0.14, hspace=0.35)

    def run(_=None) -> None:
        u, states, cycles, clocked = fake(mode[0]) if port is None else capture(port)
        recall, xor = score(u, states)
        raster_ax.clear()
        score_ax.clear()
        raster_ax.imshow(np.vstack([u[:200], u[:200], states[:200].T]), aspect="auto",
                         cmap="gray_r", interpolation="nearest")
        raster_ax.set_title(f"top two rows: input; below: 32 nodes. "
                            + ("CLOCKED: one update a step" if clocked else
                               f"LOOPS: {cycles} cycles a step"))
        score_ax.plot(DELAYS, recall, "o-", label="recall the input d steps ago")
        score_ax.plot(DELAYS, xor, "s-", label="XOR of inputs d and d+1 steps ago")
        score_ax.axhline(0.5, color="gray", ls=":", label="guessing")
        score_ax.set_ylim(0.4, 1.02)
        score_ax.set_xlabel("delay d")
        score_ax.set_ylabel("accuracy on unseen steps")
        score_ax.legend(fontsize=8)
        fig.canvas.draw_idle()

    run()
    if opts.save:
        fig.savefig(opts.save, dpi=100)
        return
    again = Button(fig.add_axes((0.55, 0.02, 0.15, 0.05)), "run again")
    switch = Button(fig.add_axes((0.28, 0.02, 0.25, 0.05)), "loops / clocked")

    def flip(_) -> None:
        mode[0] ^= 1
        if port:
            port.write(b"m")
            time.sleep(0.05)
        run()

    switch.on_clicked(flip)
    speed = Button(fig.add_axes((0.72, 0.02, 0.22, 0.05)), "next step length")
    again.on_clicked(run)

    def faster(_) -> None:
        if port:
            port.write(b"h")
            time.sleep(0.05)
        run()

    speed.on_clicked(faster)
    plt.show()


if __name__ == "__main__":
    main()
