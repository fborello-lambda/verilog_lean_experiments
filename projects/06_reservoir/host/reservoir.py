#!/usr/bin/env python3
"""Uses the chip's unclocked logic as a reservoir computer: fit a linear readout on its
state and see how much of the input's past it can recover."""
import argparse
import sys
import time
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.widgets import Button

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))
from packet import Decoder  # noqa: E402

STEPS, SPEEDS = 1024, (2, 4, 16, 64)
DELAYS = range(0, 8)


def capture(port) -> tuple[np.ndarray, np.ndarray, int]:
    """Run once and return (inputs, states, clock cycles per step)."""
    decoder, low, inputs, states, speed = Decoder(), None, [], [], 1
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
                speed, low = low.flags >> 1 & 3, None
    if len(states) < STEPS * 9 // 10:
        sys.exit(f"only {len(states)} of {STEPS} steps arrived: is the design loaded?")
    return np.array(inputs), np.array(states, dtype=float), SPEEDS[speed]


def fake() -> tuple[np.ndarray, np.ndarray, int]:
    rng = np.random.default_rng(1)
    u = rng.integers(0, 2, STEPS)
    states = rng.integers(0, 2, (STEPS, 32)).astype(float)
    for d in range(3):
        noisy = rng.random(STEPS) < 0.1 * (d + 1)
        states[:, d] = np.roll(u, d) ^ noisy
    return u, states, 4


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
    opts = parser.parse_args()
    port = None
    if not opts.fake:
        from serialport import DEFAULT_PORT, open_port
        port = open_port(opts.port or DEFAULT_PORT)
        port.timeout = 0.05

    fig, (raster_ax, score_ax) = plt.subplots(2, 1, figsize=(10, 7))
    fig.subplots_adjust(bottom=0.14, hspace=0.35)

    def run(_=None) -> None:
        u, states, cycles = fake() if port is None else capture(port)
        recall, xor = score(u, states)
        raster_ax.clear()
        score_ax.clear()
        raster_ax.imshow(np.vstack([u[:200], u[:200], states[:200].T]), aspect="auto",
                         cmap="gray_r", interpolation="nearest")
        raster_ax.set_title(f"top two rows: input; below: 32 nodes. {cycles} cycles a step")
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
