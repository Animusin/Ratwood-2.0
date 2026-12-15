"""Export one local two-way route per assigned job for hamlet_walk_test.dm."""
import argparse
from collections import Counter, defaultdict
import csv
import json
from pathlib import Path
import sys


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.reader(handle))[1:]


def point(s):
    return [int(i) for i in s.split(",")]


def route(s):
    return [point(p) for p in s.split()]


def select(starts, work):
    keys = {tuple(r[:3]): r[3].split() for r in starts}
    choices = defaultdict(list)
    for row in work:
        if row[1] in ("порт", "вне реестра SSjob"):
            continue
        if row[9] in ("пешком", "другой SCOM", "пешком по диагонали к книге", "с конвоем"):
            choices[row[0]].append(row)
    for title, options in choices.items():
        row = min(options, key=lambda r: (r[3] in ("контракты", "улица"), int(r[7]) == 0, int(r[7])))
        outward, back = map(route, row[13:15])
        assert outward[0] == back[-1] == point(row[2]), row[:4]
        assert outward[-1] == back[0] == point(row[6]), row[:4]
        assert len(outward) == 1 + int(row[7]) and len(back) == 1 + int(row[8])
        yield dict(title=title, goal=row[3], target=point(row[4]), path=row[5],
                   keys=keys[tuple(row[:3])], escorted=row[9] == "с конвоем",
                   outward=outward, back=back)


def supplies(cases):
    """Repeat the walks to specific fixtures even when the nearest workplace changes."""
    jobs = {row["title"]: row for row in cases}
    moves = {"N": (0, 1), "S": (0, -1), "E": (1, 0), "W": (-1, 0)}
    for title, target, item, steps in (
        ("Soilson", [51, 68, 2], "grown/log/tree", "NNN"),
        ("Towner", [70, 53, 2], "grown/log/tree/small", "SS"),
        ("Towner", [76, 49, 2], "grown/log/tree/small", "NWWSSSSSSSSSSSEEEEEEEENNNN"),
        ("Veteran", [77, 58, 3], "natural/saddle", "EESSWWW"),
        ("Veteran", [75, 61, 3], "roguekey/garrison", "WWWW"),
        ("Innkeeper", [74, 100, 2], "reagent_containers/glass/cup/wooden", "NNE"),
        ("Innkeeper", [70, 106, 2], "reagent_containers/glass/cup/steel", "NNEENNWWNNNNWWW"),
        ("Apothecary", [74, 118, 1], "rogueweapon/surgery/hemostat", "ESEEEEEENNN"),
        ("Towner", [101, 95, 2], "reagent_containers/glass/bucket", ""),
        ("Towner", [101, 96, 2], "roguebin/water", "ENN"),
    ):
        # The two public water checks begin outside the locked clinic.
        street = item in ("reagent_containers/glass/bucket", "roguebin/water")
        start = [101, 94, 2] if street else jobs[title]["outward"][0]
        keys = [] if street else jobs[title]["keys"]
        outward = [start]
        x, y, z = start
        for direction in steps:
            dx, dy = moves[direction]
            x, y = x + dx, y + dy
            outward.append([x, y, z])
        if target[2] != z or abs(target[0] - x) + abs(target[1] - y) != 1:
            raise ValueError(f"Check the {title} start and route to {item}")
        yield dict(title=title, keys=keys, target=target, path="/obj/item/" + item,
                   escorted=False, outward=outward, back=outward[::-1])


def tower(work):
    """Use only the physical spare key for both tower starts and both exits."""
    for row in work:
        if row[0] not in ("Magicians Associate", "Court Magician") or row[1] == "порт":
            continue
        if row[3] not in ("котёл", "контракты"):
            continue
        outward, back = map(route, row[13:15])
        start = point(row[2])
        wardrobe = [[82, 159, 2], [81, 159, 2], [80, 159, 2], [79, 159, 2],
                    [79, 158, 2], [79, 157, 2]]
        if start == [82, 158, 2]:
            wardrobe.insert(0, start)
        assert wardrobe[0] == start == outward[0] == back[-1]
        yield dict(title=row[0], goal=row[3], target=point(row[4]), path=row[5],
                   wardrobe=wardrobe, from_wardrobe=wardrobe[::-1], storage=[78, 157, 2],
                   keys=[], outward=outward, back=back)


def crossings(work, baseline, current):
    """Cover both directions of every path segment intersecting moved trees."""
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
    from tools.mapmerge2.dmm import DMM

    def generators(path):
        dmm = DMM.from_file(path)
        return {p: obj for p, key in dmm.grid.items() for obj in dmm.dictionary[key]
                if obj.split("{", 1)[0] in {
                    "/obj/effect/spawner/roguemap/tree",
                    "/obj/effect/spawner/roguemap/treeorbush",
                    "/obj/effect/spawner/roguemap/treeorstump",
                }}

    before, after = generators(baseline), generators(current)
    if Counter(before.values()) != Counter(after.values()):
        raise ValueError("Forest generator inventory changed")
    traces = set()
    routes = set()
    tiles = set()
    for i, row in enumerate(work):
        if row[1] == "вне реестра SSjob":
            continue
        for field in row[13:15]:
            path = list(map(tuple, route(field)))
            for p in path:
                if p in after:
                    raise ValueError(f"{row[0]} still crosses {after[p]} at {p}")
            j = 0
            while j < len(path):
                if path[j] not in before:
                    j += 1
                    continue
                start = max(0, j - 1)
                while j < len(path) and path[j] in before:
                    tiles.add(path[j])
                    j += 1
                segment = tuple(path[start:j+1])
                traces.add(min(segment, segment[::-1]))
                routes.add(i)
    print(f"{len(tiles)} tiles across {len(routes)} routes, {len(traces)} distinct crossings")
    if not traces:
        raise ValueError("No previous tree crossings found")
    return [dict(title=f"Crossing{i}", path="street", target=t[-1], keys=[], outward=t, back=t[::-1])
            for i, t in enumerate(sorted(traces))]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("starts", type=Path)
    parser.add_argument("work", type=Path)
    parser.add_argument("output", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--supplies", action="store_true", help="Export eight supply trips and two public water checks")
    mode.add_argument("--tower", action="store_true", help="Borrow and return the tower key at both starts")
    mode.add_argument("--crossings", type=Path, nargs=2, metavar=("BEFORE", "AFTER"),
                        help="Instead export changed outdoor route segments from two Hamlet DMMs")
    args = parser.parse_args()
    cases = list(select(read(args.starts), read(args.work)))
    if len(cases) != 64:
        parser.error(f"Expected 64 roles, got {len(cases)}")
    if args.supplies:
        cases = list(supplies(cases))
    if args.tower:
        cases = list(tower(read(args.work)))
        if len(cases) != 4:
            parser.error(f"Expected four tower trips, got {len(cases)}")
    if args.crossings:
        cases = crossings(read(args.work), *args.crossings)
    args.output.write_text(json.dumps(cases, separators=(",", ":")), encoding="utf-8")
