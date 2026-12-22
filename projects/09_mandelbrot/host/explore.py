#!/usr/bin/env python3
"""Explore the Mandelbrot set drawn by the board. The picture fills in row by row.

Left click zooms in on a point, right click zooms out, arrows pan, + and - change the
iteration limit, a starts or stops an automatic dive, r goes back to the whole set.
"""
import argparse
import sys
import time
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.animation import FuncAnimation

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))

WIDTH, HEIGHT = 160, 120
ONE = 1 << 24
LIMIT = 5 << 23  # 2.5, the farthest a corner may be
HOME = (-0.55, 0.0, 3.4, 64)  # centre x, centre y, width, iteration limit
DIVE = (-0.743643, 0.131825)  # a spot with detail at every depth we can reach


def counts(cx: np.ndarray, cy: np.ndarray, maxit: np.ndarray) -> np.ndarray:
    """The same integer arithmetic as the board (lean/Mandel.lean)."""
    x, y, n = np.zeros_like(cx), np.zeros_like(cx), np.zeros_like(cx)
    alive = np.ones(cx.shape, bool)
    for _ in range(int(maxit.max(initial=0))):
        ax, ay = np.abs(x), np.abs(y)
        xx, yy, xy = ax * ax >> 24, ay * ay >> 24, ax * ay >> 23
        alive &= (xx + yy <= 4 * ONE) & (n < maxit)
        if not alive.any():
            break
        negative = (x < 0) != (y < 0)  # sign of 2xy, from the old x and y
        x = np.where(alive, xx - yy + cx, x)
        y = np.where(alive, np.where(negative, -xy, xy) + cy, y)
        n += alive
    return n


def check(path: str) -> None:
    def signed(h: str) -> int:
        v = int(h, 16)
        return v - (1 << 28) if v >> 27 else v

    lines = Path(path).read_text().split()
    cx, cy, m, want = (np.array(c, np.int64) for c in zip(
        *((signed(s[:7]), signed(s[7:14]), int(s[14:16], 16), int(s[16:], 16)) for s in lines)))
    wrong = int((counts(cx, cy, m) != want).sum())
    if wrong or not lines:
        sys.exit(f"FAIL: Python differs from Lean on {wrong} of {len(lines)} points")
    print(f"PASS: Python matches Lean on {len(lines)} points")


def view_words(cx: float, cy: float, width: float, maxit: int) -> tuple[int, int, int, int]:
    """Turn a centre and width into what the board takes, clamped to what it accepts."""
    step = min(max(round(width / WIDTH * ONE), 1), 1 << 19)
    x0 = min(max(round(cx * ONE) - step * WIDTH // 2, -LIMIT), LIMIT)
    y0 = min(max(round(cy * ONE) - step * HEIGHT // 2, -LIMIT), LIMIT)
    return x0, y0, step, min(max(maxit, 1), 255)


def command(words: tuple[int, int, int, int], ident: int) -> bytes:
    x0, y0, step, maxit = words
    body = (b"V" + x0.to_bytes(4, "big", signed=True) + y0.to_bytes(4, "big", signed=True)
            + step.to_bytes(3, "big") + bytes([maxit, ident]))
    return body + bytes([sum(body) & 0xFF])


class Rows:
    """Find row messages in the byte stream, dropping damaged ones."""

    def __init__(self) -> None:
        self.buffer = bytearray()

    def feed(self, data: bytes) -> list[tuple[int, int, bytes]]:
        self.buffer += data
        found, size = [], WIDTH + 5
        while True:
            start = self.buffer.find(b"\xa5\x5a")
            if start < 0:
                del self.buffer[:-1]
                return found
            del self.buffer[:start]
            if len(self.buffer) < size:
                return found
            body = self.buffer[2:size - 1]
            if sum(body) & 0xFF == self.buffer[size - 1] and body[1] < HEIGHT:
                found.append((body[0], body[1], bytes(body[2:])))
                del self.buffer[:size]
            else:
                del self.buffer[:2]


class Board:
    def __init__(self, path: str | None) -> None:
        from serialport import DEFAULT_PORT, open_port
        self.port = open_port(path or DEFAULT_PORT)
        self.port.timeout = 0
        self.rows = Rows()

    def request(self, words, ident: int) -> None:
        self.port.write(command(words, ident))

    def poll(self):
        return self.rows.feed(self.port.read(65536))


class Fake:
    def request(self, words, ident: int) -> None:
        x0, y0, step, maxit = words
        cx = x0 + step * np.arange(WIDTH, dtype=np.int64)
        cy = y0 + step * np.arange(HEIGHT, dtype=np.int64)
        gx, gy = np.meshgrid(cx, cy)
        image = counts(gx, gy, np.full(gx.shape, maxit, np.int64)).astype(np.uint8)
        self.pending = [(ident, r, image[r].tobytes()) for r in range(HEIGHT)]

    def poll(self):
        done, self.pending = self.pending[:8], self.pending[8:]
        return done


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port")
    parser.add_argument("--fake", action="store_true", help="compute on the laptop, no board")
    parser.add_argument("--save", help="write one picture and exit")
    parser.add_argument("--check", metavar="VECTORS", help="compare with the Lean model")
    opts = parser.parse_args()
    if opts.check:
        check(opts.check)
        return
    board = Fake() if opts.fake else Board(opts.port)

    view = list(HOME)
    state = {"id": 0, "maxit": 64, "rows": set(), "started": 0.0, "took": None, "dive": False}
    image = np.zeros((HEIGHT, WIDTH))
    plt.rcParams.update({"keymap.back": [], "keymap.forward": [], "keymap.home": []})
    fig, ax = plt.subplots(figsize=(9.6, 7.6), layout="constrained")
    colours = plt.get_cmap("turbo").copy()
    colours.set_over("black")  # points that never escaped
    shown = ax.imshow(image, cmap=colours, interpolation="nearest", vmin=0, vmax=1)
    ax.set_axis_off()

    def request() -> None:
        state["id"] = (state["id"] + 1) % 256
        state["words"] = view_words(*view)
        state["maxit"] = state["words"][3]
        state["rows"], state["took"], state["started"] = set(), None, time.monotonic()
        board.request(state["words"], state["id"])

    def draw(_=None) -> None:
        for ident, row, pixels in board.poll():
            if ident == state["id"]:
                image[row] = np.frombuffer(pixels, np.uint8)
                state["rows"].add(row)
        maxit = state["maxit"]
        # colour by the square root of the count, to spread out the low values
        shown.set_data(np.where(image >= maxit, 2.0, np.sqrt(image / maxit)))
        if len(state["rows"]) == HEIGHT and state["took"] is None:
            state["took"] = time.monotonic() - state["started"]
        elif state["took"] is None and time.monotonic() - state["started"] > 8:
            request()  # a row was lost, or the board was not ready
        step = state["words"][2]
        took = f"{state['took']:.1f} s" if state["took"] is not None else "drawing"
        ax.set_title(f"x {view[0]:.7f}  y {view[1]:.7f}  zoom {3.4 * ONE / (step * WIDTH):,.0f}x"
                     f"  limit {maxit}  {took}" + ("  [finest step]" if step == 1 else ""))
        if state["dive"] and state["took"] is not None:
            if step <= 4:
                state["dive"] = False
            else:
                view[2] *= 0.6
                view[3] = min(255, view[3] + 8)
                request()

    def click(event) -> None:
        if event.inaxes is not ax or event.button not in (1, 3):
            return
        x0, y0, step, _ = state["words"]
        view[0] = (x0 + step * event.xdata) / ONE
        view[1] = (y0 + step * event.ydata) / ONE
        view[2] = step * WIDTH / ONE * (0.35 if event.button == 1 else 1 / 0.35)
        view[2] = min(view[2], 5.0)
        request()

    def key(event) -> None:
        pan = {"left": (-1, 0), "right": (1, 0), "up": (0, -1), "down": (0, 1)}
        if event.key in pan:
            view[0] += pan[event.key][0] * view[2] / 4
            view[1] += pan[event.key][1] * view[2] / 4
        elif event.key in ("+", "="):
            view[3] = min(255, view[3] + 32)
        elif event.key == "-":
            view[3] = max(16, view[3] - 32)
        elif event.key == "r":
            view[:] = HOME
            state["dive"] = False
        elif event.key == "a":
            state["dive"] = not state["dive"]
            if not state["dive"]:
                return
            view[:2] = DIVE
        else:
            return
        request()

    request()
    if opts.save:
        end = time.monotonic() + 10
        while len(state["rows"]) < HEIGHT and time.monotonic() < end:
            draw()
            time.sleep(0.01)
        draw()
        fig.savefig(opts.save, dpi=100)
        return
    fig.canvas.mpl_connect("button_press_event", click)
    fig.canvas.mpl_connect("key_press_event", key)
    animation = FuncAnimation(fig, draw, interval=50, cache_frame_data=False)
    plt.show()
    del animation


if __name__ == "__main__":
    main()
