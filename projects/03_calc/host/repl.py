"""Send each typed line to the calculator and print its answer. Ctrl-D quits."""

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common" / "host"))
from serialport import DEFAULT_PORT, open_port  # noqa: E402

try:
    import readline  # noqa: F401  (arrow keys and history in input())
except ImportError:
    pass


def main() -> int:
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--port", default=DEFAULT_PORT)
    opts = args.parse_args()

    with open_port(opts.port) as port:
        print("Type a calculation such as 2+2 or 99*99. Ctrl-D quits.")
        while True:
            try:
                line = input("> ")
            except EOFError:
                print()
                return 0
            if not line:
                continue
            port.reset_input_buffer()
            # Sent as typed: the board does the validating, not this script.
            port.write(line.encode() + b"\n")
            reply = port.readline()
            if not reply:
                print("no answer: unplugging clears the design, so run `make flash`")
            else:
                print(reply.decode(errors="replace").rstrip())


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(0)
