"""Report dungeon population and nominal values in initialized balance surveys.

Count each shelf/box item once. Use nearest same-tile or cardinal contact that
also permits a return to the same ladder. Do not equate value with proceeds.
"""
import argparse
import csv
from pathlib import Path

from access_graph import City, STEP, offset, tiles
from audit_dungeon_routes import BRANCHES, OPENINGS, WALK


def contacts(level, start):
    outward = level.search(start, **WALK)
    back = level.search(start, reverse=True, **WALK)
    distance = {}
    for p, prev in outward.items():
        distance[p] = distance[prev] + 1 if prev else 0
    return {p: d for p, d in distance.items() if p in back}


def near(level, p, costs):
    choices = (p, *(offset(p, d) for d in STEP))
    return min((costs[q] for q in choices if q in costs and p not in level.denied.get(q, ())
                and p not in level.crawl_edges.get(q, ())), default=None)


# Require a trade good in each guaranteed cache. The cistern is optional.
TRADE = {
    "archive": "/obj/item/natural/hide/cured",
    "ossuary": "/obj/item/reagent_containers/powder/salt",
    "spinners": "/obj/item/natural/silk",
    "spring": "/obj/item/reagent_containers/food/snacks/rogue/honey",
}


CONTENTS = {
    "archive": {TRADE["archive"], "/obj/item/book/rogue/tales3", "/obj/item/clothing/mask/rogue/spectacles"},
    "ossuary": {TRADE["ossuary"], "/obj/item/natural/cloth/bandage", "/obj/item/clothing/ring/silver"},
    "spinners": {TRADE["spinners"], "/obj/item/natural/cloth", "/obj/item/flint"},
    "spring": {TRADE["spring"], "/obj/item/natural/cloth/bandage",
               "/obj/item/reagent_containers/food/snacks/rogue/truffles"},
    "cistern": {"/obj/item/rogueore/" + k for k in ("coal", "copper", "tin")},
}


def audit(source, baseline=False):
    level = City(source)
    if level.tile_count != 80000:
        raise ValueError(f"{source}: incomplete dungeon")
    exits, actors, items = [], [], []
    caches = {}
    for pos, _, _, atoms in tiles(source):
        for a in atoms:
            kind = a["type"]
            if "origin" in a:
                continue
            if kind == "/obj/structure/dungeon_exit":
                exits.append(pos)
            elif kind.startswith("/mob/living/") and not kind.endswith("/consistent"):
                if "awake" not in a:
                    raise ValueError(f"{source}: missing dungeon-balance flag")
                actors.append((pos, a))
            elif kind.startswith("/obj/item/") and not a.get("fixed"):
                if "appraisal" not in a:
                    raise ValueError(f"{source}: missing item appraisal at {pos}")
                items.append((pos, a))
            elif a.get("name") in OPENINGS:
                caches[pos] = OPENINGS[a["name"]][0]
    if not exits or not actors or not items:
        raise ValueError(f"{source}: incomplete measurements")
    hamlet = sorted(exits) == sorted(pair[0] for pair in BRANCHES.values())
    if not hamlet and (caches or len(exits) != 3):
        raise ValueError(f"{source}: unexpected dungeon entrances {exits}")
    for start in sorted(exits):
        branch = next((name for name, (entry, _) in BRANCHES.items() if start == entry), None) if hamlet else None
        costs = contacts(level, start)
        if not costs:
            raise ValueError(f"{source}: ladder blocked at {start}")
        row = dict(run=source.parent.name, branch=branch or "rockhill", x=start[0], y=start[1], z=start[2])
        residents = [(near(level, p, costs), a) for p, a in actors]
        stock = []
        for p, a in items:
            box = level.boxes.get(p, {}) if a.get("container") else {}
            if box.get("locked") or box.get("welded"):
                continue
            stock.append((near(level, p, costs), a))
        for limit in (15, 35, 55):
            mobs = [a for d, a in residents if d is not None and d <= limit]
            awake = [a["type"] for a in mobs if a["awake"]]
            loot = [a for d, a in stock if d is not None and d <= limit]
            yield "distances", dict(**row, steps=limit, cells=sum(d <= limit for d in costs.values()),
                                    awake=len(awake), dead=sum(a["dead"] for a in mobs),
                                    carbon=sum(k.startswith("/mob/living/carbon/") for k in awake),
                                    retaliate=sum("/retaliate/" in k for k in awake),
                                    items=len(loot), appraisal=sum(a["appraisal"] for a in loot),
                                    quote=sum(a.get("quote", 0) for a in loot))
        if not hamlet:
            continue
        pair = {"ossuary", "archive"} if branch == "hamlet" else {"spinners", "spring"}
        found = set()
        for p, label in caches.items():
            if (p[0] < 130) != (branch == "hamlet"):
                continue
            if label in found or label not in pair | {"cistern"}:
                raise ValueError(f"{source}: duplicate or misplaced {label} at {p}")
            found.add(label)
            box = level.boxes[p]
            if box.get("locked") or box.get("welded"):
                raise ValueError(f"Sealed {label} at {p}")
            contents = {}
            for q, a in items:
                if q != p or a.get("container") != box["type"]:
                    continue
                if a["type"] in contents:
                    raise ValueError(f"{source}: duplicate cache item in {label} at {p}")
                contents[a["type"]] = a.get("quote", 0)
                yield "caches", dict(**row, cache=label, item=a["type"], appraisal=a["appraisal"],
                                     quote=a.get("quote", 0))
            if baseline:
                continue
            if set(contents) != CONTENTS[label]:
                raise ValueError(f"{source}: wrong {label} contents {contents}")
            if label in TRADE and contents[TRADE[label]] <= 0:
                raise ValueError(f"{source}: no offer for {TRADE[label]} in {label}")
        if not pair <= found:
            raise ValueError(f"{source}: missing caches {pair - found}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("surveys", type=Path, nargs="+")
    parser.add_argument("--baseline", type=Path, action="append", default=[],
                        help="include an old survey without enforcing the new cache manifest")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    records = {"distances": [], "caches": []}
    for path in args.baseline + args.surveys:
        for category, data in audit(path, path in args.baseline):
            records[category].append(data)
    for category, data in records.items():
        with (args.out / f"{category}.csv").open("w", encoding="utf-8", newline="") as output:
            if data:
                writer = csv.DictWriter(output, fieldnames=data[0].keys())
                writer.writeheader()
                writer.writerows(data)
        print(category, len(data))
