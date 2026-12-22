#!/bin/sh
set -eu
install -m644 "$(dirname "$0")/99-tangnano9k.rules" /etc/udev/rules.d/
udevadm control --reload-rules
udevadm trigger
echo "installed; unplug and replug the board"
