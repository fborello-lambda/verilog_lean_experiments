"""Decoder for the 8-byte packets of common/rtl/packet.v (model: common/lean/Packet.lean)."""
from dataclasses import dataclass


@dataclass(frozen=True)
class Msg:
    kind: int
    index: int
    flags: int
    value: int


class Decoder:
    """Feed it bytes as they arrive; it returns the valid packets and resynchronises on errors."""

    def __init__(self) -> None:
        self.buffer = bytearray()
        self.dropped = 0

    def feed(self, data: bytes) -> list[Msg]:
        self.buffer += data
        found = []
        while len(self.buffer) >= 8:
            if self.buffer[0] != 0xA5 or sum(self.buffer[1:7]) % 256 != self.buffer[7]:
                del self.buffer[0]
                self.dropped += 1
                continue
            k, i, f = self.buffer[1:4]
            found.append(Msg(k, i, f, int.from_bytes(self.buffer[4:7], "big")))
            del self.buffer[:8]
        return found
