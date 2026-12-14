#!/usr/bin/env python3
"""Check that each physical barrier has at least one visible DMI layer.

Run from the repository root with a complete hamlet_survey.dm capture.
An empty base state is common on smoothed walls. Include generated overlays,
not just the base icon, and reject unlinked ladder00 even if it gets new art.
"""

import argparse
from collections import Counter
import csv
from functools import lru_cache
import json
from pathlib import Path
import re

from render_survey import frame, parts


BARRIER = re.compile(r"/(?:bars|ladder|wallladder|stairs|grille|portcullis|rope_ladder|railing|"
                     r"roguewindow|drawbridge|grate|grating|lattice|swindow|barricade)(?:/|$)")


@lru_cache(maxsize=50000)
def pixels(key):
    image = frame(*key)
    return 0 if image is None else sum(image.getchannel("A").histogram()[1:])


def audit(world, output):
    failures = []
    with output.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow("map x y z type density dir icon state layers visible pixels".split())
        for tag in ("city", "dungeon", "forest", "dream"):
            counts = Counter()
            roots = set()
            footprints = []
            with (world / f"{tag}.jsonl").open("rb") as lines:
                for line in lines:
                    x, y, z, _, atoms = json.loads(line)
                    for item in atoms:
                        path = item["type"]
                        if not (path.startswith("/turf/closed/") or BARRIER.search(path)):
                            continue
                        # One atom can occupy several turfs. Require its
                        # rendered origin even if it is later in the file.
                        if "origin" in item:
                            footprints.append((x, y, z, path, item["origin"]))
                            continue
                        view = item.get("view")
                        layers = [pixels(k) for _, _, _, k in parts(view, 0, 0)] if view else []
                        group = "closed" if path.startswith("/turf/") else BARRIER.search(path)[0].strip("/")
                        counts[group] += 1
                        asset, state = view[:2] if view else ("", "")
                        if not sum(layers) or state == "ladder00":
                            failures.append((tag, x, y, z, path, state))
                        if not path.startswith("/turf/"):
                            roots.add((x, y, z, path))
                        writer.writerow([tag, x, y, z, path, item["density"], item["dir"], asset, state,
                                         len(layers), sum(map(bool, layers)), sum(layers)])
            for x, y, z, path, origin in footprints:
                if (*origin, path) not in roots:
                    failures.append((tag, x, y, z, path, f"missing origin {origin}"))
            print(tag, dict(counts))
    if failures:
        raise SystemExit(f"{len(failures)} invisible barriers or disconnected ladders. First 20: {failures[:20]}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    parser.add_argument("--csv", type=Path)
    args = parser.parse_args()
    audit(args.capture, args.csv or args.capture / "barriers.csv")
