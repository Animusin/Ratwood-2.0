"""Plan full-visibility Dream Seeker views from a Hamlet world survey."""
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


def forest_cells(path):
    """Select mapped sites in a forest survey, in local DMM coordinates."""
    points = set()
    wild = ("/obj/structure/flora", "/obj/structure/glowshroom", "/obj/structure/roguerock",
            "/obj/structure/spider", "/obj/structure/closet/dirthole")
    with path.open(encoding="utf-8-sig") as stream:
        for line in stream:
            x, y, z, area, objects = json.loads(line)
            if not (1 <= x <= 128 and 1 <= y <= 128 and 1 <= z <= 3):
                raise ValueError(f"{path} contains a non-forest coordinate {(x, y, z)}")
            interior = any(tag in area for tag in ("/dungeon/", "/indoors/", "/hamlet_camp"))
            if interior and "/open/" in objects[0]["type"]:
                points.add((x, y, z))
            for obj in objects[1:]:
                kind = obj["type"]
                if not obj.get("container") and kind.startswith(("/obj/machinery/", "/obj/structure/")) and not kind.startswith(wild):
                    points.add((x, y, z))
                    break
    if not points:
        raise ValueError("No targets in forest survey")
    return points


def packed_cells(path, bounds, station_start):
    """Use the exact packed.json passed to hamlet_survey.dm, in world coordinates."""
    regions = json.loads(bounds.read_text(encoding="utf-8-sig"))
    box = regions.get(path.stem)
    if not isinstance(box, list) or len(box) != 6 or not all(type(v) is int for v in box):
        raise ValueError(f"Missing or invalid bounds for {path.stem} in {bounds}")
    dx, dy, first, width, height, levels = box
    if min(dx, dy) < 0 or min(first, width, height, levels, station_start) < 1:
        raise ValueError(f"Invalid origin or dimensions for {path.stem}")
    points = set()
    seen = set()
    # Ignore wilderness scenery. Include stairs, machines, furniture, starts,
    # loose items and mobs, even in otherwise empty outdoor or cave locations.
    targets = ("/obj/structure/", "/obj/machinery/", "/obj/effect/landmark/", "/obj/item/", "/mob/living/")
    wild = ("/obj/structure/flora", "/obj/structure/roguerock", "/obj/structure/glowshroom",
            "/obj/structure/fluff/rock", "/obj/structure/underworld")
    with path.open(encoding="utf-8-sig") as stream:
        for line in stream:
            x, y, z, area, atoms = json.loads(line)
            p = (x, y, z)
            if p in seen or not (1 <= x <= width and 1 <= y <= height and 1 <= z <= levels):
                raise ValueError(f"Repeated or out-of-bounds tile {p} in {path}")
            seen.add(p)
            turf = atoms[0]["type"]
            if "/indoors" in area and "/open/" in turf and "openspace" not in turf:
                points.add(p)
            elif any(not a.get("container") and a["type"].startswith(targets)
                     and not a["type"].startswith(wild) for a in atoms[1:]):
                points.add(p)
    if len(seen) != width * height * levels or not points:
        raise ValueError(f"Incomplete or empty survey for {path.stem}")
    return points, (dx, dy, first - station_start), width, height


def covered(p, center):
    # Keep one tile around each target for shifted sprites and nearby walls.
    return p[2] == center[2] and abs(p[0]-center[0]) <= 9 and abs(p[1]-center[1]) <= 7


def plan(points, previous, height=192, width=128):
    pending = {p for p in points if not any(covered(p, c) for c in previous)}
    views = []
    for z in sorted({p[2] for p in pending}):
        floor = {p for p in pending if p[2] == z}
        while floor:
            scores = Counter()
            for x, y, _ in floor:
                for i in range(max(11, x-9), min(width-10, x+9)+1):
                    for j in range(max(9, y-7), min(height-8, y+7)+1):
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


def panorama():
    """Cover both maps at 41x35, with a one-tile buffer at every edge."""
    frames = ["wide"]
    for z in (1, 2, 3, 4, 5, 8, 9, 10):
        for y in ((176, 144, 112, 80, 48, 17) if z <= 5 else (112, 80, 48, 17)):
            frames.extend((x, y, z) for x in (20, 50, 80, 109))
    return frames


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", nargs="*", type=Path, help="city surfaces.csv and/or fixtures.csv")
    parser.add_argument("--forest", type=Path, help="forest.jsonl from the loaded Hamlet survey")
    parser.add_argument("--packed", type=Path, help="Local survey file named for a packed region, e.g. vl_manor.jsonl")
    parser.add_argument("--bounds", type=Path, help="packed.json used by hamlet_survey.dm")
    parser.add_argument("--station-start", type=int, help="First city Z in the SURVEY log")
    parser.add_argument("--seen", action="append", type=Path, default=[], help="Confirmed prior camera coordinates as JSON triples")
    parser.add_argument("--out", type=Path, required=True, help="New photos.json, never overwritten")
    parser.add_argument("--panorama", action="store_true", help="Complete city and forest at 41x35")
    args = parser.parse_args()
    if args.panorama:
        if args.sources or args.forest or args.packed or args.bounds or args.seen or args.station_start is not None:
            parser.error("--panorama only takes --out")
        frames = panorama()
        with args.out.open("x", encoding="utf-8") as stream:
            json.dump(frames, stream)
        print(f"City and forest panoramic views={len(frames) - 1}")
        raise SystemExit(0)
    if sum(map(bool, (args.sources, args.forest, args.packed))) != 1:
        parser.error("Provide city CSV files, --forest or --packed")
    # Camera triples are world X/Y and station-relative Z, including CentCom Z0.
    if args.packed:
        if not args.bounds or args.station_start is None:
            parser.error("--packed requires --bounds and --station-start")
        targets, (dx, dy, dz), width, height = packed_cells(args.packed, args.bounds, args.station_start)
        name = args.packed.stem
    else:
        if args.bounds or args.station_start is not None:
            parser.error("--bounds and --station-start require --packed")
        targets = forest_cells(args.forest) if args.forest else cells(args.sources)
        dx, dy, dz = 0, 0, 7 if args.forest else 0
        width, height = 128, 128 if args.forest else 192
        name = "Forest" if args.forest else "City"
    prior = []
    for source in args.seen:
        for point in json.loads(source.read_text(encoding="utf-8-sig")):
            if not isinstance(point, list) or len(point) != 3 or not all(type(v) is int for v in point):
                raise ValueError(f"Expected a list of camera coordinates in {source}")
            x, y, z = point
            prior.append((x-dx, y-dy, z-dz))
    result = plan(targets, prior, height=height, width=width)
    if not all(any(covered(p, c) for c in prior + result) for p in targets):
        raise ValueError("Inspection plan missed targets")
    with args.out.open("x", encoding="utf-8") as stream:
        json.dump([(x+dx, y+dy, z+dz) for x, y, z in result], stream)
    print(f"{name} targets={len(targets)} prior views={len(prior)} additional views={len(result)}")
