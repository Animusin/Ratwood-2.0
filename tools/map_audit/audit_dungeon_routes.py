#!/usr/bin/env python3
"""Check both Hamlet approaches in an initialized dungeon survey, after generation."""

import argparse
from pathlib import Path

from access_graph import City, STEP, offset, path, tiles
from audit_smallforest import AuditFailure, require


# Locations in the two-level dungeon, independent of world z offsets.
BRANCHES = {
    "hamlet": ((99, 108, 2), (99, 120, 1)),
    "forest": ((159, 41, 2), (160, 53, 1)),
}
# Offsets from local (6, 6), the crossroads in a 10 by 10 through-room.
OPENINGS = {
    "sexton's effects": ("ossuary", -4, 3),
    "weaver's basket": ("spinners", -4, -2),
    "sluice keeper's box": ("cistern", 2, 3),
    "registrar's strongbox": ("archive", -4, -3),
    "forager's creel": ("spring", 2, -4),
}
# These legacy objects used missing sprites even in full visibility.
SCENERY = {
    "/obj/structure/flora/tree/evil": ("icons/roguetown/misc/foliagetall.dmi", {"wv1", "wv2"}),
    "/obj/machinery/light/rogue/campfire/pyre":
        ("icons/roguetown/misc/lighting.dmi", {"badfire0", "badfire1", "badfiree"}),
    "/obj/item/reagent_containers/food/snacks/smallrat/dead":
        ("icons/roguetown/mob/monster/rat.dmi", {"srat1"}),
}
WALK = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False)


def audit_galleries(level, thrones):
    """Use only the interior of each hall, never a shortcut through adjacent rooms."""
    for x, y, z in thrones:
        require((x + 5, y - 8, z) in level.stairs, f"Vigil missing stairs by throne {(x, y, z)}")
        bounds = {(i, j, k) for i in range(x - 7, x + 8)
                  for j in range(y - 12, y + 3) for k in (z, z + 1)}
        blocked = level.walk - bounds
        ports = {(x, y - 12, z), (x - 7, y - 5, z), (x + 7, y - 5, z), (x, y + 2, z)}
        targets = ports | {(x, y, z + 1), (x - 4, y - 9, z + 1), (x, y - 10, z + 1)}
        for entrance in ports:
            out = level.search(entrance, exclude=blocked, **WALK)
            back = level.search(entrance, exclude=blocked, reverse=True, **WALK)
            missing = targets - (out.keys() & back.keys())
            require(not missing, f"Vigil blocked from {entrance}: {missing}")
        print(f"vigil throne={x},{y},{z} entrances={len(ports)} gallery=connected")


def audit_fork(level, center):
    """Prove both aisles work even with the opposite half and side passages closed."""
    x, y, z = center
    other = x, y + 23, z
    spans = []
    for side in (-1, 1):
        aisle = {(x + side * dx, y + dy, z) for dx in range(7) for dy in range(24)}
        blocked = level.walk - aisle
        out = level.search(center, exclude=blocked, **WALK)
        back = level.search(center, exclude=blocked, reverse=True, **WALK)
        targets = {other, (x + side * 6, y + 11, z)}
        missing = targets - (out.keys() & back.keys())
        require(not missing, f"Blocked fork at {center} on side {side}: {missing}")
        spans.append(len(path(out, other)) - 1)
    return spans


def audit_ferry(level, supplies):
    """Check the raised deck from either ladder with the entire lower bypass excluded."""
    bounds = {(x, y, 2) for x in range(154, 167) for y in range(58, 71)}
    landings = {(157, 64, 1), (164, 64, 1)}
    deck = {(x, y, 2) for x, y, _ in landings}
    hatch, inside = (160, 61, 2), (160, 60, 2)
    require(landings | deck <= level.ladders, "Missing ferry ladder")
    require(hatch in level.secrets, "Ferry secret wall missing")
    box = level.boxes.get((161, 60, 2), {})
    require(box.get("name") == "ferryman's hamper" and not any(
        box.get(key) for key in ("locked", "welded", "opened")), "Check ferry hamper")
    expected = ["/obj/item/reagent_containers/food/snacks/rogue/crackerscooked"] * 3 + ["/obj/item/natural/fibers"]
    require(sorted(supplies) == sorted(expected), f"Unexpected ferry supplies: {supplies}")
    targets = deck | {(156, 62, 2), (164, 62, 2), (160, 63, 2), (160, 62, 2)}
    for start in sorted(landings):
        blocked = level.walk - bounds - {start}
        for reverse in (False, True):
            closed = level.search(start, exclude=blocked, reverse=reverse, **WALK)
            require(targets <= closed.keys(), f"Ferry deck blocked at {start}: {targets - closed.keys()}")
            require(inside not in closed, f"Ferry secret bypassed at {start}")
            opened = level.search(start, exclude=blocked, reverse=reverse, secrets=True, **WALK)
            require(inside in opened, f"Ferry chamber blocked at {start}")
    print("ferry ladders=2 deck=connected chamber=sealed release=connected")


def audit(source):
    require(source.suffix == ".jsonl", "Supply the dungeon.jsonl from hamlet_survey.dm")
    level = City(source)
    require(level.tile_count == 200 * 200 * 2, "Incomplete dungeon survey")
    exits = []
    mobs = []
    thrones = set()
    altars = set()
    shelves = {}
    scenery = 0
    archive = None
    supplies = []
    for p, _, _, objects in tiles(source):
        for obj in objects:
            if p == (161, 60, 2) and obj.get("container") == "/obj/structure/closet/crate/chest/wicker":
                supplies.append(obj["type"])
            if obj["type"] in SCENERY and "view" in obj:
                icon, states = SCENERY[obj["type"]]
                view = obj["view"]
                require(view[0] == icon and view[1] in states,
                        f"Unexpected sprite for {obj['type']} at {p}: {view[:2]}")
                scenery += 1
            if (obj["type"].startswith("/mob/living/") and not obj["type"].endswith("/consistent")
                    and "origin" not in obj):
                mobs.append(p)
            if p[2] == 1 and obj["type"] == "/obj/structure/chair/wood/rogue/throne":
                thrones.add(p)
            if p[2] == 1 and obj["type"].startswith("/obj/structure/table/church"):
                altars.add((p[0], p[1] + 2, p[2]))
            if obj["type"] == "/obj/structure/dungeon_exit":
                exits.append(p)
            if obj.get("name") == "registrar's strongbox":
                archive = p
            if obj["type"] == "/obj/structure/bookcase":
                shelves[p] = [o["type"] for o in objects if o.get("container") == obj["type"]
                              and o["type"].startswith("/obj/item/book/")]
    print(f"legacy scenery sprites checked={scenery}")
    audit_galleries(level, thrones & altars)
    audit_ferry(level, supplies)
    if archive:
        x, y, z = archive
        books = [shelves.get((x + offset, y + 6, z), []) for offset in (0, 1, 6)]
        require(all(len(shelf) == 3 for shelf in books) and len(set().union(*books)) == 9,
                f"Archive shelves empty or missing volumes: {books}")
        print("archive shelves=3 unique_books=9")
    require(sorted(exits) == sorted(p for p, _ in BRANCHES.values()), f"Unexpected ladders: {exits}")
    for name, (start, center) in BRANCHES.items():
        local = {"ossuary", "archive"} if name == "hamlet" else {"spinners", "spring"}
        caches = {}
        x, y, z = center
        second = x, y + 23, z
        for p, box in level.boxes.items():
            if box.get("name") not in OPENINGS or (p[0] < 130) != (name == "hamlet"):
                continue
            kind, dx, dy = OPENINGS[box["name"]]
            cx, cy = p[0] - dx, p[1] - dy
            require(kind not in caches, f"{name} duplicate cache: {kind}")
            caches[kind] = (cx, cy, p[2])
            if (cx, cy, p[2]) != center:
                # The survey doesn't say which socket was used. Reject rooms
                # where every possible socket is within the protected radius.
                ports = ((cx - 5, cy), (cx + 4, cy), (cx, cy - 5), (cx, cy + 4))
                require(any(max(abs(px - start[0]), abs(py - start[1])) > 24 for px, py in ports),
                        f"{name} extra cache {kind} too close to the ladder at {p}")
        require(local <= set(caches) <= local | {"cistern"}, f"{name} incorrect caches: {caches}")
        locations = {caches[k]: k for k in local}
        require(set(locations) == {center, second}, f"Incorrect sequence for {name}: {caches}")
        west, east = audit_fork(level, center)
        out = level.search(start, **WALK)
        back = level.search(start, reverse=True, **WALK)
        reached = out.keys() & back.keys()
        # Check the whole central aisle, all three onward sockets and the
        # lower two assembly positions occupied by the following players.
        targets = {(x, row, z) for row in range(y - 6, y + 5)}
        targets.update({(x - 5, y, z), (x + 4, y, z)})
        targets.update((x, row, z) for row in range(y + 18, y + 28))
        targets.update({(x - 5, y + 23, z), (x + 4, y + 23, z)})
        require(targets <= reached, f"{name} blocked or one-way: {sorted(targets - reached)}")
        require(all((p[0] < 130) == (name == "hamlet") for p in out),
                f"{name} crosses the dungeon divider")
        # A room could have led only to a sealed pocket despite intact doors.
        onward = [(x - 6, y, z), (x + 5, y, z), (x, y + 5, z)]
        continuation = [p for p in onward if p in reached]
        require(continuation, f"{name} first room has no dry connection beyond its walls")
        # Include animals and bodies. This measures density, not combat power.
        nearby = {p for p in reached if len(path(out, p)) - 1 <= 35}
        population = sum(any(q in nearby and p not in level.denied.get(q, ())
                             and p not in level.crawl_edges.get(q, ())
                             for q in (p, *(offset(p, d) for d in STEP))) for p in mobs)
        print(f"{name} room={locations[center]} second={locations[second]} "
              f"west={west} east={east} depth={len(path(out, second))-1} caches={','.join(sorted(caches))} out={len(path(out, center))-1} "
              f"back={len(path(back, center))-1} dry_exits={len(continuation)} "
              f"dry_round_trip_tiles={len(reached)} within35={len(nearby)} mobs35={population}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("survey", type=Path, help="Path to dungeon.jsonl")
    try:
        audit(parser.parse_args().survey)
    except AuditFailure as error:
        raise SystemExit(f"FAIL: {error}")
