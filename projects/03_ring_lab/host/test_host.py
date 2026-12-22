"""Check the Python decoder against packets produced by the Lean model."""
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "common/host"))
from packet import Decoder, Msg  # noqa: E402

lines = Path(sys.argv[1]).read_text().split()
stream, expected = bytearray(), []
for line in lines:
    head, raw = line[:12], bytes.fromhex(line[12:])
    expected.append(Msg(int(head[:2], 16), int(head[2:4], 16), int(head[4:6], 16),
                        int(head[6:], 16)))
    stream += raw
decoder, got = Decoder(), []
rng = random.Random(1)
i = 0
while i < len(stream):
    n = rng.randint(1, 20)
    got += decoder.feed(bytes(stream[i:i + n]))
    i += n
assert got == expected and decoder.dropped == 0, "decoder disagrees with the Lean model"
damaged = bytearray(stream[:16])
damaged[3] ^= 0x10
assert Decoder().feed(bytes(damaged)) == [expected[1]], "did not recover from a bad byte"
print(f"PASS: Python decodes {len(got)} Lean packets")
