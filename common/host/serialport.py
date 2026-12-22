"""Open the board's serial port, explaining why when it cannot be opened."""

import errno
import os
import sys
from pathlib import Path

import serial

# The second port of the on-board debugger is the UART.
DEFAULT_PORT = "/dev/serial/by-id/usb-SIPEED_JTAG_Debugger_FactoryAIOT_Pro-if01-port0"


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
