#!/usr/bin/env python3
"""Live view of the heat button. Keys: + more sensitive, - less, t toggle mode, z recalibrate."""
import argparse
import sys
import time
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.animation import FuncAnimation

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))
from packet import Decoder, Msg  # noqa: E402

KEEP = 3600  # about a minute


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port")
    parser.add_argument("--fake", action="store_true", help="made-up data, no board needed")
    parser.add_argument("--save", help="run for --seconds, write one picture and exit")
    parser.add_argument("--seconds", type=float, default=5.0)
    opts = parser.parse_args()
    port, decoder = None, Decoder()
    if not opts.fake:
        from serialport import DEFAULT_PORT, open_port
        port = open_port(opts.port or DEFAULT_PORT)
        port.timeout = 0
        port.reset_input_buffer()

    counts, baselines, state, tick = [], [], {"lit": 0, "sens": 12, "count": 0}, [0]

    def poll() -> None:
        if port:
            messages = decoder.feed(port.read(65536))
        else:
            tick[0] += 1
            count = 300000 + (400 if tick[0] % 80 > 50 else 0) + tick[0] % 7 * 10
            messages = [Msg(8, 0, 0xC0, count), Msg(8, 1, 0xC0, 300000)]
        for m in messages:
            if m.kind != 8:
                continue
            state["lit"], state["sens"] = m.flags & 7, m.flags >> 4
            if m.index == 0:
                state["count"] = m.value
            elif m.value:
                counts.append(state["count"])
                baselines.append(m.value)
                del counts[:-KEEP], baselines[:-KEEP]

    plt.rcParams["keymap.zoom"] = []
    fig, ax = plt.subplots(figsize=(10, 5), layout="constrained")

    def draw(_=None) -> None:
        poll()
        ax.clear()
        ax.set_ylabel("change from resting value (%)")
        if not counts:
            ax.set_title("waiting for data: is the heat design loaded?")
            return
        ax.plot([100 * (c - b) / b for c, b in zip(counts, baselines)])
        for k in range(1, 7):
            for sign in (-1, 1):
                ax.axhline(sign * k * 100 / 2 ** state["sens"], color="gray", lw=0.5)
        ax.set_title(f"{'#' * state['lit']}{'.' * (6 - state['lit'])}   sensitivity "
                     f"{state['sens']}   keys: + - t z")

    if opts.save:
        end = time.monotonic() + opts.seconds
        while time.monotonic() < end:
            poll()
            time.sleep(0.05)
        draw()
        fig.savefig(opts.save, dpi=100)
        return

    def key(event) -> None:
        if port and event.key in ("+", "-", "t", "z"):
            port.write(event.key.encode())

    fig.canvas.mpl_connect("key_press_event", key)
    animation = FuncAnimation(fig, draw, interval=100, cache_frame_data=False)
    plt.show()
    del animation


if __name__ == "__main__":
    main()
