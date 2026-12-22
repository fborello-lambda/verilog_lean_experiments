#!/usr/bin/env python3
"""Sliders for two numbers; the board multiplies them with random bits and this plots how
the estimate closes in as the streams get longer."""
import argparse
import sys
import time
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.widgets import CheckButtons, Slider

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))
from packet import Decoder  # noqa: E402

LENGTHS = {k: 2**k for k in range(4, 16)} | {16: 65535}


class Board:
    def __init__(self, path: str | None) -> None:
        from serialport import DEFAULT_PORT, open_port
        self.port = open_port(path or DEFAULT_PORT)
        self.port.timeout = 0.05
        self.correlated = False  # the board's setting; its reset button clears it

    def run(self, a: int, b: int, correlated: bool) -> dict[int, int]:
        for _ in range(2):  # once more if our idea of the board's toggle was wrong
            self.port.reset_input_buffer()
            toggle = b"c" if correlated != self.correlated else b""
            self.port.write(b"A" + bytes([a]) + b"B" + bytes([b]) + toggle + b"g")
            self.correlated = correlated
            decoder, result = Decoder(), {}
            end = time.monotonic() + 2.0
            while time.monotonic() < end and 16 not in result:
                for m in decoder.feed(self.port.read(512)):
                    if m.kind == 5:
                        result[m.index] = m.value
                        self.correlated = bool(m.flags & 1)
            if self.correlated == correlated:
                return result
        return result


class Fake:
    def run(self, a: int, b: int, correlated: bool) -> dict[int, int]:
        exact = min(a, b) * 256 if correlated else a * b
        return {k: exact * n // 65536 + (n // 40 if k < 10 else 0) for k, n in LENGTHS.items()}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port")
    parser.add_argument("--fake", action="store_true", help="made-up data, no board needed")
    parser.add_argument("--save", help="write one picture and exit")
    opts = parser.parse_args()
    board = Fake() if opts.fake else Board(opts.port)

    fig, (value_ax, error_ax) = plt.subplots(2, 1, figsize=(9, 7), sharex=True)
    fig.subplots_adjust(bottom=0.2)
    a_slider = Slider(fig.add_axes((0.15, 0.09, 0.5, 0.03)), "A", 0, 255, valinit=180, valstep=1)
    b_slider = Slider(fig.add_axes((0.15, 0.04, 0.5, 0.03)), "B", 0, 255, valinit=90, valstep=1)
    box = CheckButtons(fig.add_axes((0.72, 0.03, 0.25, 0.1)), ["shared random byte"])

    def update(_=None) -> None:
        a, b, corr = int(a_slider.val), int(b_slider.val), box.get_status()[0]
        result = board.run(a, b, corr)
        value_ax.clear()
        error_ax.clear()
        if not result:
            value_ax.set_title("no answer: is the stochastic design loaded?")
        else:
            ks = sorted(result)
            lengths = [LENGTHS[k] for k in ks]
            estimate = [result[k] / LENGTHS[k] for k in ks]
            product = a * b / 65536
            value_ax.semilogx(lengths, estimate, "o-", label="board")
            value_ax.axhline(product, color="green", label="A x B")
            if corr:
                value_ax.axhline(min(a, b) / 256, color="red", ls="--", label="min(A, B)")
            value_ax.legend()
            value_ax.set_title(f"{a}/256 x {b}/256 = {product:.4f}, board says {estimate[-1]:.4f}")
            error_ax.loglog(lengths, [abs(e - product) + 1e-6 for e in estimate], "o-")
            error_ax.loglog(lengths, [n**-0.5 / 2 for n in lengths], ":", color="gray",
                            label="1 / (2 sqrt n)")
            error_ax.legend()
        value_ax.set_ylabel("estimate")
        error_ax.set_ylabel("error")
        error_ax.set_xlabel("bits in the stream")
        fig.canvas.draw_idle()

    a_slider.on_changed(update)
    b_slider.on_changed(update)
    box.on_clicked(update)
    update()
    if opts.save:
        fig.savefig(opts.save, dpi=100)
    else:
        plt.show()


if __name__ == "__main__":
    main()
