"""Print the board's lines and check that each is well formed and follows the previous one."""

import argparse
import errno
import os
import sys
from pathlib import Path

import serial

PORT = "/dev/serial/by-id/usb-SIPEED_JTAG_Debugger_FactoryAIOT_Pro-if01-port0"


def parse(raw: bytes) -> int | None:
    """Return the count in `NN bbbbbb\\r\\n`, or None. Mirrors `parse` in the Lean model."""
    try:
        value = int(raw[:2])
    except ValueError:
        return None
    return value if 0 <= value < 64 and raw == f"{value:02d} {value:06b}\r\n".encode() else None


def holders(port: str) -> list[str]:
    """Describe the processes of this user that have the port open."""
    device, found = os.path.realpath(port), []
    for proc in Path("/proc").glob("[0-9]*"):
        try:
            if any(os.path.realpath(fd) == device for fd in (proc / "fd").iterdir()):
                command = (proc / "cmdline").read_bytes().replace(b"\0", b" ").decode().strip()
                found.append(f"PID {proc.name}: {command}")
        except OSError:
            continue  # exited, or belongs to another user
    return found


def open_port(path: str) -> serial.Serial:
    try:
        return serial.Serial(path, 115200, timeout=2)
    except serial.SerialException as error:
        if error.errno == errno.EBUSY:
            lines = "".join(f"\n  {h}" for h in holders(path))
            sys.exit(f"{path} is in use by:{lines}\nClose it (kill <PID>) and try again.")
        sys.exit(f"cannot open {path}: is the board plugged in? ({error})")


def main() -> int:
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--port", default=PORT)
    args.add_argument("--count", type=int, default=0, help="stop after this many lines")
    opts = args.parse_args()

    previous, seen, bad = None, 0, 0
    with open_port(opts.port) as port:
        port.reset_input_buffer()
        port.readline()  # probably a partial line
        while opts.count == 0 or seen < opts.count:
            raw = port.readline()
            if not raw:
                print("no data for 2 s: unplugging clears the design, so run `make flash`", file=sys.stderr)
                return 1
            value = parse(raw)
            note = ""
            if value is None:
                note = "  <- malformed"
                bad += 1
            elif previous is not None and value != (previous + 1) % 64 and value != 1:
                note = "  <- skipped"  # 1 is the first line after a reset
                bad += 1
            print(f"{raw.decode(errors='replace').rstrip()}{note}", flush=True)
            previous, seen = value, seen + 1
    print(f"{seen} lines, {bad} bad")
    return 1 if bad else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(0)
