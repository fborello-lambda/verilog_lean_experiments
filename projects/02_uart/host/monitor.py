"""Print the board's lines and check that each is well formed and follows the previous one."""

import argparse
import sys

import serial

PORT = "/dev/serial/by-id/usb-SIPEED_JTAG_Debugger_FactoryAIOT_Pro-if01-port0"


def parse(raw: bytes) -> int | None:
    """Return the count in `NN bbbbbb\\r\\n`, or None. Mirrors `parse` in the Lean model."""
    try:
        value = int(raw[:2])
    except ValueError:
        return None
    return value if 0 <= value < 64 and raw == f"{value:02d} {value:06b}\r\n".encode() else None


def main() -> int:
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--port", default=PORT)
    args.add_argument("--count", type=int, default=0, help="stop after this many lines")
    opts = args.parse_args()

    previous, seen, bad = None, 0, 0
    with serial.Serial(opts.port, 115200, timeout=2) as port:
        port.reset_input_buffer()
        port.readline()  # probably a partial line
        while opts.count == 0 or seen < opts.count:
            raw = port.readline()
            if not raw:
                print("no data for 2 s", file=sys.stderr)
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
