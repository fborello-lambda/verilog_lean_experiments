"""Draw where nextpnr placed a design: one square per logic tile, coloured by module."""
import collections
import json
import re
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

SHOWN = 8  # modules with their own colour; smaller ones are drawn as "other"


def main(netlist: str, out: str, title: str) -> None:
    with open(netlist) as f:
        cells = json.load(f)["modules"]["top"]["cells"]
    modules = collections.defaultdict(list)
    rings = {}
    for name, cell in cells.items():
        bel = re.match(r"X(\d+)Y(\d+)/", cell["attributes"].get("NEXTPNR_BEL", ""))
        if not bel:
            continue
        tile = int(bel[1]), int(bel[2])
        modules[name.split(".")[0] if name.startswith("u_") and "." in name else "top"].append(tile)
        ring = re.fullmatch(r"u_ro\.r(\d+)_\d+", name)
        if ring:
            rings[int(ring[1])] = tile

    ranked = sorted(modules, key=lambda m: -len(modules[m]))
    for small in ranked[SHOWN:]:
        modules["other"] += modules.pop(small)

    # A tile holds several cells; give it to the module with the most cells there.
    owners = collections.defaultdict(collections.Counter)
    for module, tiles in modules.items():
        for tile in tiles:
            owners[tile][module] += 1

    fig, ax = plt.subplots(figsize=(12, 8), layout="constrained")
    colours = plt.get_cmap("tab10")
    for i, module in enumerate(sorted(modules, key=lambda m: -len(modules[m]))):
        tiles = [t for t, c in owners.items() if c.most_common(1)[0][0] == module]
        if module == "u_ro":  # rings stay visible even inside another block
            tiles = list(rings.values())
        if tiles:
            ax.scatter(*zip(*tiles), s=150 if module == "u_ro" else 55, color=colours(i),
                       marker="s", zorder=3 if module == "u_ro" else 2,
                       label=f"{module} ({len(modules[module])} cells)")
    for number, (x, y) in rings.items():
        ax.annotate(str(number), (x, y), xytext=(0, 8), textcoords="offset points", ha="center")
    ax.set(xlim=(-1, 47), ylim=(29, -1), xlabel="tile X", ylabel="tile Y", title=title)
    ax.set_aspect("equal")
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.09), ncols=4)
    fig.savefig(out, dpi=100)


if __name__ == "__main__":
    main(*sys.argv[1:])
