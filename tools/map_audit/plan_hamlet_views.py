"""Plan remaining full-visibility inspection views from Hamlet survey CSV files."""
import argparse
import csv
import json
from collections import Counter
from pathlib import Path


def cells(paths):
    points = set()
    for path in paths:
        with path.open(encoding="utf-8-sig", newline="") as stream:
            for row in csv.DictReader(stream):
                p = tuple(int(row[k]) for k in ("x", "y", "z"))
                if not (1 <= p[0] <= 128 and 1 <= p[1] <= 192 and 1 <= p[2] <= 5):
                    raise ValueError(f"{path} contains a non-city coordinate {p}")
                points.add(p)
    if not points:
        raise ValueError("No targets in CSV files")
    return points


def covered(p, center):
    # Keep one tile around each target for shifted sprites and nearby walls.
    return p[2] == center[2] and abs(p[0]-center[0]) <= 9 and abs(p[1]-center[1]) <= 7


def plan(points, previous):
    pending = {p for p in points if not any(covered(p, c) for c in previous)}
    views = []
    for z in range(1, 6):
        floor = {p for p in pending if p[2] == z}
        while floor:
            scores = Counter()
            for x, y, _ in floor:
                for i in range(max(11, x-9), min(118, x+9)+1):
                    for j in range(max(9, y-7), min(184, y+7)+1):
                        scores[i, j, z] += 1
            if not scores:
                # The outermost row may require a view centred closer to the edge.
                center = min(floor)
            else:
                high = max(scores.values())
                candidates = [p for p, count in scores.items() if count == high]
                # Prefer a tight framing with the most peripheral object still visible.
                def distance(center):
                    return sum((center[0]-p[0])**2 + (center[1]-p[1])**2 for p in floor if covered(p, center))
                center = min(candidates, key=lambda c: (distance(c), c))
            views.append(center)
            floor = {p for p in floor if not covered(p, center)}
    return views


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", nargs="+", type=Path, help="surfaces.csv and/or fixtures.csv")
    parser.add_argument("--seen", action="append", type=Path, default=[], help="Confirmed prior camera coordinates as JSON triples")
    parser.add_argument("--out", type=Path, required=True, help="New photos.json, never overwritten")
    args = parser.parse_args()
    targets = cells(args.sources)
    prior = []
    for source in args.seen:
        for point in json.loads(source.read_text(encoding="utf-8-sig")):
            if not isinstance(point, list) or len(point) != 3 or not all(type(v) is int for v in point):
                raise ValueError(f"Expected a list of camera coordinates in {source}")
            prior.append(tuple(point))
    result = plan(targets, prior)
    if not all(any(covered(p, c) for c in prior + result) for p in targets):
        raise ValueError("Inspection plan missed targets")
    with args.out.open("x", encoding="utf-8") as stream:
        json.dump(result, stream)
    print(f"City targets={len(targets)} prior views={len(prior)} additional views={len(result)}")
