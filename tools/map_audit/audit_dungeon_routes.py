#!/usr/bin/env python3
"""Check both Hamlet approaches in an initialized dungeon survey, after generation."""

import argparse
from pathlib import Path

from access_graph import City, path, tiles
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
}
WALK = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False)


def audit(source):
    require(source.suffix == ".jsonl", "Supply the dungeon.jsonl from hamlet_survey.dm")
    level = City(source)
    require(level.tile_count == 200 * 200 * 2, "Incomplete dungeon survey")
    exits = []
    for p, _, _, objects in tiles(source):
        for obj in objects:
            if obj["type"] == "/obj/structure/dungeon_exit":
                exits.append(p)
    require(sorted(exits) == sorted(p for p, _ in BRANCHES.values()), f"Unexpected ladders: {exits}")
    for name, (start, center) in BRANCHES.items():
        x, y, z = center
        rooms = [kind for title, (kind, dx, dy) in OPENINGS.items()
                 if level.boxes.get((x + dx, y + dy, z), {}).get("name") == title]
        require(len(rooms) == 1, f"No compact room at {center}")
        out = level.search(start, **WALK)
        back = level.search(start, reverse=True, **WALK)
        reached = out.keys() & back.keys()
        # Check the whole central aisle, all three onward sockets and the
        # lower two assembly positions occupied by the following players.
        targets = {(x, row, z) for row in range(y - 6, y + 5)}
        targets.update({(x - 5, y, z), (x + 4, y, z)})
        require(targets <= reached, f"{name} blocked or one-way: {sorted(targets - reached)}")
        require(all((p[0] < 130) == (name == "hamlet") for p in out),
                f"{name} crosses the dungeon divider")
        # A room could have led only to a sealed pocket despite intact doors.
        onward = [(x - 6, y, z), (x + 5, y, z), (x, y + 5, z)]
        continuation = [p for p in onward if p in reached]
        require(continuation, f"{name} first room has no dry connection beyond its walls")
        print(f"{name} room={rooms[0]} out={len(path(out, center))-1} "
              f"back={len(path(back, center))-1} dry_exits={len(continuation)} "
              f"dry_round_trip_tiles={len(reached)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("survey", type=Path, help="Path to dungeon.jsonl")
    try:
        audit(parser.parse_args().survey)
    except AuditFailure as error:
        raise SystemExit(f"FAIL: {error}")
