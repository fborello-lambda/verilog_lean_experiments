"""Fail unless every hold violation in a nextpnr log ends at the random-bit synchronizer."""
import re
import sys

log = open(sys.argv[1]).read()
blocks = re.split(r"(?=(?:ERROR|Warning): Hold/min time violation for)", log)[1:]
for block in blocks:
    path = re.split(r"\nInfo: (?:Max|Critical|Slack)", block)[0]
    sinks = re.findall(r"hold\s+\S+\s+\S+\s+Source (\S+)", path)
    if not sinks or any(not s.startswith("u_raw.meta") for s in sinks):
        sys.exit(f"unexpected hold violation:\n{path[:2000]}")
