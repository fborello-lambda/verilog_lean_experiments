#!/usr/bin/env python3
"""Live viewers for the ring-oscillator lab. Run `lab.py VIEW`; VIEW is one of
thermometer, camera, speed, puf, scope, covert, aging, trng."""
import argparse
import collections
import csv
import math
import random
import sys
import time
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.animation import FuncAnimation

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))
from packet import Decoder, Msg  # noqa: E402

CLOCK_HZ = 27e6
SCAN_S, FAST_S = 270_000 / CLOCK_HZ, 27_000 / CLOCK_HZ
DATA = Path(__file__).resolve().parents[1] / "build"
HELP = "keys: H heater A, J heater B, h heaters off, r new reference, q quit"


class Board:
    def __init__(self, path: str) -> None:
        from serialport import open_port
        self.port = open_port(path)
        self.port.timeout = 0
        self.port.reset_input_buffer()
        self.decoder = Decoder()

    def send(self, command: str) -> None:
        self.port.write(command.encode())

    def read(self) -> list[Msg]:
        return self.decoder.feed(self.port.read(65536))


class FakeBoard:
    """Made-up data, to try the viewers without hardware (--fake)."""

    def __init__(self) -> None:
        self.mode, self.ring, self.heat, self.temp = "S", 0, 0, 0.0
        self.last, self.seq = time.monotonic(), 0
        self.base = [65e6 * random.uniform(0.95, 1.05) for _ in range(16)]

    def send(self, command: str) -> None:
        for c in command:
            if c in "ST":
                self.mode = c
            elif c in "0123456789abcdef":
                self.mode, self.ring = "F", int(c, 16)
            elif c in "HJh":
                self.heat = 0 if c == "h" else self.heat | (1 if c == "H" else 2)

    def read(self) -> list[Msg]:
        now = time.monotonic()
        dt, self.last = min(now - self.last, 0.2), now
        self.temp += (bin(self.heat).count("1") - self.temp) * dt / 8
        out = []
        if self.mode == "T":
            for _ in range(int(dt * 500)):
                self.seq = (self.seq + 1) % 256
                out.append(Msg(3, self.seq, self.heat, random.getrandbits(24)))
            return out
        fast = self.mode == "F"
        for _ in range(max(1, int(dt / (FAST_S if fast else SCAN_S)))):
            i = self.ring if fast else self.seq % 16
            self.seq += 1
            hz = self.base[i] * (1 - 0.002 * self.temp) + random.gauss(0, 2e3)
            out.append(Msg(2 if fast else 1, i, self.heat,
                           int(hz * (FAST_S if fast else SCAN_S))))
        return out


class View:
    start = "S"

    def __init__(self, board, fig) -> None:
        self.board, self.fig = board, fig
        self.latest: dict[int, float] = {}
        self.reference: dict[int, float] | None = None
        self.scans = 0
        self.heat = 0
        self.started = time.monotonic()

    def on_message(self, m: Msg) -> None:
        self.heat = m.flags & 3
        if m.kind == 1:
            self.latest[m.index] = m.value / SCAN_S
            if m.index == 15 and len(self.latest) == 16:
                self.scans += 1
                self.on_scan()

    def on_scan(self) -> None:
        if self.reference is None and self.scans >= 5:
            self.reference = dict(self.latest)

    def drift(self) -> np.ndarray:
        """Per ring, percent change in speed since the reference scan."""
        if self.reference is None:
            return np.zeros(16)
        return np.array([100 * (self.latest[i] / self.reference[i] - 1) for i in range(16)])

    def status(self) -> str:
        heat = {0: "off", 1: "bank A", 2: "bank B", 3: "both"}[self.heat]
        return f"heater {heat}    {HELP}"

    def key(self, k: str) -> None:
        if k in ("H", "J", "h"):
            self.board.send(k)
        elif k == "r":
            self.reference = None
            self.scans = 0

    def draw(self) -> None:
        raise NotImplementedError


class Thermometer(View):
    def __init__(self, board, fig):
        super().__init__(board, fig)
        self.ax = fig.add_subplot()
        self.points = collections.deque(maxlen=3000)
        self.line, = self.ax.plot([], [])
        self.ax.set_xlabel("seconds")
        self.ax.set_ylabel("mean ring speed change (%)\nlower = warmer (or lower voltage)")

    def on_scan(self):
        super().on_scan()
        if self.reference:
            self.points.append((time.monotonic() - self.started, self.drift().mean()))

    def draw(self):
        if self.points:
            self.line.set_data(*zip(*self.points))
            self.ax.relim()
            self.ax.autoscale_view()
        now = f"{self.points[-1][1]:+.3f} %" if self.points else "taking the reference"
        self.ax.set_title(f"Chip thermometer: {now}\n{self.status()}", fontsize=9)


class Camera(View):
    def __init__(self, board, fig):
        super().__init__(board, fig)
        self.ax = fig.add_subplot()
        self.image = self.ax.imshow(np.zeros((4, 4)), cmap="inferno", interpolation="bicubic",
                                    extent=(0, 4, 4, 0), vmin=-0.05, vmax=0.3)
        fig.colorbar(self.image, ax=self.ax, label="slow-down since reference (%), a proxy for heat")
        self.ax.set_xticks([])
        self.ax.set_yticks([])
        for (x, y, name) in ((0.05, 0.25, "heater A"), (2.95, 3.85, "heater B")):
            self.ax.text(x, y, name, color="cyan", fontsize=8)

    def draw(self):
        grid = -self.drift().reshape(4, 4)
        self.image.set_data(grid)
        self.image.set_clim(min(-0.05, grid.min()), max(0.3, grid.max()))
        note = "" if self.reference else "taking the reference... "
        self.ax.set_title(f"Die thermal camera {note}\n{self.status()}", fontsize=9)


class Speed(View):
    def __init__(self, board, fig):
        super().__init__(board, fig)
        self.bars_ax, self.map_ax = fig.subplots(1, 2)
        self.bars = self.bars_ax.bar(range(16), [0] * 16)
        self.bars_ax.set_xlabel("ring (4 per row, top left first)")
        self.bars_ax.set_ylabel("MHz")
        self.image = self.map_ax.imshow(np.zeros((4, 4)), cmap="viridis")
        fig.colorbar(self.image, ax=self.map_ax, label="% from the die average")

    def draw(self):
        if len(self.latest) < 16:
            return
        mhz = np.array([self.latest[i] / 1e6 for i in range(16)])
        for bar, v in zip(self.bars, mhz):
            bar.set_height(v)
        self.bars_ax.set_ylim(mhz.min() * 0.97, mhz.max() * 1.01)
        rel = 100 * (mhz / mhz.mean() - 1)
        self.image.set_data(rel.reshape(4, 4))
        self.image.set_clim(-max(0.5, abs(rel).max()), max(0.5, abs(rel).max()))
        self.bars_ax.set_title(f"Speed test: fastest ring {mhz.argmax()}, "
                               f"slowest {mhz.argmin()}", fontsize=9)


class Puf(View):
    """One bit per pair of neighbouring rings: which of the two is faster. Shown, never saved."""

    def __init__(self, board, fig):
        super().__init__(board, fig)
        self.ax = fig.add_subplot()
        self.first: list[int] | None = None
        self.ones = np.zeros(8)
        self.count = 0

    def on_scan(self):
        bits = [int(self.latest[2 * i] > self.latest[2 * i + 1]) for i in range(8)]
        self.first = self.first or bits
        self.ones += bits
        self.count += 1

    def draw(self):
        if not self.count:
            return
        p = self.ones / self.count
        now = [int(v > 0.5) for v in p]
        stable = np.maximum(p, 1 - p)
        self.ax.clear()
        self.ax.bar(range(8), 100 * stable)
        self.ax.set_ylim(50, 101)
        self.ax.set_xlabel("ring pair")
        self.ax.set_ylabel("% of scans giving the same bit")
        flips = sum(a != b for a, b in zip(now, self.first))
        self.ax.set_title(f"PUF fingerprint: {''.join(map(str, now))}   scans: {self.count}   "
                          f"bits changed since start: {flips}\n{self.status()}", fontsize=9)


class Scope(View):
    """One ring sampled about 600 times a second: supply and temperature, as the ring feels them."""

    start = "5"

    def __init__(self, board, fig):
        super().__init__(board, fig)
        self.trace = collections.deque(maxlen=2000)
        self.wave, self.spectrum = fig.subplots(2, 1)

    def on_message(self, m):
        self.heat = m.flags & 3
        if m.kind == 2:
            self.trace.append(m.value / FAST_S / 1e6)

    def key(self, k):
        if k in "0123456789abcdef" and len(k) == 1:
            self.board.send(k)
            self.trace.clear()
        else:
            super().key(k)

    def draw(self):
        if len(self.trace) < 64:
            return
        y = np.array(self.trace)
        self.wave.clear()
        self.wave.plot(y, linewidth=0.6)
        self.wave.set_ylabel("MHz")
        self.wave.set_title("Droop scope: keys 0-9 a-f pick the ring; H/J/h switch the load\n"
                            f"{self.status()}", fontsize=9)
        self.spectrum.clear()
        self.spectrum.semilogy(np.abs(np.fft.rfft(y - y.mean()))[1:])
        self.spectrum.set_xlabel("frequency bin (no fixed sample rate, so no Hz)")


def covert_decode(samples: list[tuple[float, float]], start: float, period: float,
                  nbits: int) -> list[int]:
    """A bit is 1 if the ring got slower over its period than the trend of the signal."""
    slopes = []
    for i in range(nbits):
        t = np.array([s for s, _ in samples if start + i * period <= s < start + (i + 1) * period])
        v = np.array([v for s, v in samples
                      if start + i * period <= s < start + (i + 1) * period])
        slopes.append(np.polyfit(t, v, 1)[0] if len(t) > 2 else 0.0)
    middle = (max(slopes) + min(slopes)) / 2
    return [int(s < middle) for s in slopes]


class Covert(View):
    """The heater sends bits as heat; the ring at the other end of the logic reads them."""

    message = [1, 0, 1, 1, 0, 0, 1, 0]

    def __init__(self, board, fig, period: float):
        super().__init__(board, fig)
        self.period = period
        self.ax = fig.add_subplot()
        self.samples: list[tuple[float, float]] = []
        self.sent = -1
        self.begin = time.monotonic() + 3

    def on_scan(self):
        self.samples.append((time.monotonic(), sum(self.latest.values()) / 16e6))

    def draw(self):
        now = time.monotonic()
        i = math.floor((now - self.begin) / self.period)
        if 0 <= i <= len(self.message) and i > self.sent:
            self.sent = i
            self.board.send("h")
            if i < len(self.message) and self.message[i]:
                self.board.send("HJ")
        text = "".join(map(str, self.message))
        result = "sending..."
        if i >= len(self.message):
            got = covert_decode(self.samples, self.begin, self.period, len(self.message))
            errors = sum(a != b for a, b in zip(got, self.message))
            result = f"received {''.join(map(str, got))}, {errors} wrong bits"
        self.ax.clear()
        if self.samples:
            t, v = zip(*self.samples)
            self.ax.plot([x - self.begin for x in t], v)
        for k, bit in enumerate(self.message):
            if bit:
                self.ax.axvspan(k * self.period, (k + 1) * self.period, alpha=0.2, color="red")
        self.ax.set_xlabel("seconds (red: heaters on)")
        self.ax.set_ylabel("mean MHz")
        self.ax.set_title(f"Thermal covert channel: sent {text}, {result}", fontsize=9)


class Aging(Thermometer):
    """Append the ring speeds to a CSV once a minute, to compare days or weeks later."""

    def __init__(self, board, fig):
        super().__init__(board, fig)
        DATA.mkdir(exist_ok=True)
        self.path = DATA / "aging.csv"
        self.logged = 0.0

    def on_scan(self):
        super().on_scan()
        if time.monotonic() - self.logged >= 60 or not self.logged:
            self.logged = time.monotonic()
            with self.path.open("a", newline="") as f:
                csv.writer(f).writerow([int(time.time())] +
                                       [int(self.latest[i]) for i in range(16)])

    def draw(self):
        super().draw()
        self.ax.set_title(f"Aging log: one row a minute in {self.path}", fontsize=9)


def bias_and_entropy(histogram: np.ndarray) -> tuple[float, float]:
    """Fraction of one bits, and Shannon entropy per byte."""
    total = histogram.sum()
    ones = sum(bin(v).count("1") * n for v, n in enumerate(histogram)) / (8 * total)
    p = histogram[histogram > 0] / total
    return float(ones), float(-(p * np.log2(p)).sum())


class Trng(View):
    start = "T"

    def __init__(self, board, fig):
        super().__init__(board, fig)
        self.histogram = np.zeros(256)
        self.last: int | None = None
        self.lost = 0
        self.pixels = collections.deque([0] * 128 * 64, maxlen=128 * 64)
        self.bytes_ax, self.noise_ax = fig.subplots(1, 2)
        self.noise = self.noise_ax.imshow(np.zeros((64, 128)), cmap="gray", vmin=0, vmax=1)
        self.noise_ax.set_axis_off()

    def on_message(self, m):
        if m.kind != 3:
            return
        if self.last is not None:
            self.lost += (m.index - self.last - 1) % 256
        self.last = m.index
        for byte in m.value.to_bytes(3, "big"):
            self.histogram[byte] += 1
            self.pixels.extend((byte >> i) & 1 for i in range(8))

    def draw(self):
        if not self.histogram.sum():
            return
        ones, entropy = bias_and_entropy(self.histogram)
        self.bytes_ax.clear()
        self.bytes_ax.bar(range(256), self.histogram, width=1)
        self.noise.set_data(np.array(self.pixels).reshape(64, 128))
        self.bytes_ax.set_title(f"Random bytes: {int(self.histogram.sum())}, lost packets "
                                f"{self.lost}\nones {100 * ones:.2f} %, entropy {entropy:.3f} "
                                "of 8 bits (not a certification)", fontsize=9)


VIEWS = {"thermometer": Thermometer, "camera": Camera, "speed": Speed, "puf": Puf,
         "scope": Scope, "covert": Covert, "aging": Aging, "trng": Trng}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("view", choices=VIEWS)
    parser.add_argument("--port", help="serial device (default: the board's second port)")
    parser.add_argument("--fake", action="store_true", help="made-up data, no board needed")
    parser.add_argument("--bit-seconds", type=float, default=4.0, help="covert channel speed")
    parser.add_argument("--save", help="run for --seconds, write one picture and exit")
    parser.add_argument("--seconds", type=float, default=5.0)
    opts = parser.parse_args()

    if opts.fake:
        board = FakeBoard()
    else:
        from serialport import DEFAULT_PORT
        board = Board(opts.port or DEFAULT_PORT)

    plt.rcParams["keymap.home"] = ["home"]  # free the keys the viewers use
    plt.rcParams["keymap.xscale"] = []
    plt.rcParams["keymap.yscale"] = []
    plt.rcParams["keymap.fullscreen"] = []
    plt.rcParams["keymap.grid"] = []
    fig = plt.figure(figsize=(10, 6), layout="constrained")
    extra = (opts.bit_seconds,) if opts.view == "covert" else ()
    view = VIEWS[opts.view](board, fig, *extra)
    board.send("h" + view.start)

    def poll() -> None:
        for message in board.read():
            view.on_message(message)

    if opts.save:
        end = time.monotonic() + opts.seconds
        next_draw = 0.0
        while time.monotonic() < end:
            poll()
            if time.monotonic() >= next_draw:
                view.draw()
                next_draw = time.monotonic() + 0.3
            time.sleep(0.02)
        view.draw()
        fig.savefig(opts.save, dpi=100)
        board.send("hS")
        return

    def frame(_) -> None:
        poll()
        view.draw()

    fig.canvas.mpl_connect("key_press_event", lambda e: view.key(e.key or ""))
    fig.canvas.mpl_connect("close_event", lambda e: board.send("hS"))
    animation = FuncAnimation(fig, frame, interval=100, cache_frame_data=False)
    plt.show()
    del animation


if __name__ == "__main__":
    main()
