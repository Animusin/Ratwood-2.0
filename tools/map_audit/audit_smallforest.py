#!/usr/bin/env python3
"""Regression audit for Rogue Hamlet's three-level smallforest map."""

from __future__ import annotations

import argparse
from collections import Counter, deque
from pathlib import Path

from render_tgm import Atom, Tile, parse_tgm


NATURALSTONE = "/turf/open/floor/rogue/naturalstone"
OPENSPACE = "/turf/open/transparent/openspace"
GENERATOR_TURFS = {
    "/turf/open/floor/rogue/dirt",
    "/turf/open/floor/rogue/dirt/road",
    "/turf/open/floor/rogue/volcanic",
    "/turf/open/water",
    "/turf/open/water/cleanshallow",
    "/turf/open/water/ocean",
}
ROUTE_LINES = [
    [(73, 104), (70, 98), (62, 90), (48, 82)],
    [(48, 82), (38, 69), (44, 56), (60, 49), (78, 52), (88, 66), (82, 82), (65, 90), (48, 82)],
    [(48, 82), (56, 74), (64, 69), (74, 61), (78, 52)],
    [(94, 44), (88, 48), (78, 52)],
    [(44, 56), (42, 48), (37, 42), (36, 36), (36, 32), (27, 28), (23, 24)],
    [(38, 69), (30, 65), (22, 60), (16, 52)],
    [(94, 44), (102, 36), (108, 28), (112, 18)],
    [(44, 103), (50, 101), (56, 96), (62, 90)],
    [(101, 85), (96, 84), (92, 83), (88, 82), (82, 82)],
    [(62, 15), (55, 18), (48, 24), (42, 28), (36, 32)],
]
MODULES = {
    "Bridge Den": ((9, 69, 34, 87), "/area/rogue/under/dungeon/oldgoblincamp", 14, 17, 0),
    "Green Cloister": ((98, 49, 125, 68), "/area/rogue/under/dungeon/tricksntraps", 15, 17, 0),
    "Sunken Church": ((4, 89, 44, 126), "/area/rogue/under/dungeon/sunkenchurch", 29, 34, 1),
    "Drow Outpost": ((100, 73, 123, 96), "/area/rogue/under/dungeon/drowfort", 17, 25, 1),
    "Wizard Tower": ((62, 6, 79, 21), "/area/rogue/under/dungeon/wizarddungeon", 9, 14, 0),
}


class AuditFailure(RuntimeError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AuditFailure(message)


def bresenham(start: tuple[int, int], end: tuple[int, int]):
    x0, y0 = start
    x1, y1 = end
    dx = abs(x1 - x0)
    sx = 1 if x0 < x1 else -1
    dy = -abs(y1 - y0)
    sy = 1 if y0 < y1 else -1
    error = dx + dy
    while True:
        yield x0, y0
        if (x0, y0) == (x1, y1):
            return
        doubled = 2 * error
        if doubled >= dy:
            error += dy
            x0 += sx
        if doubled <= dx:
            error += dx
            y0 += sy


def widened_routes() -> set[tuple[int, int]]:
    centers: set[tuple[int, int]] = set()
    for points in ROUTE_LINES:
        for start, end in zip(points, points[1:]):
            centers.update(bresenham(start, end))
    return {
        (x + offset_x, y + offset_y)
        for x, y in centers
        for offset_x in (-1, 0, 1)
        for offset_y in (-1, 0, 1)
    }


def atom(tile: Tile, prefix: str) -> Atom | None:
    return next((candidate for candidate in tile.atoms if candidate.path.startswith(prefix)), None)


def flood(open_cells: set[tuple[int, int]], starts: set[tuple[int, int]]) -> set[tuple[int, int]]:
    seen = set(starts)
    queue = deque(starts)
    while queue:
        x, y = queue.popleft()
        for neighbor in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if neighbor in open_cells and neighbor not in seen:
                seen.add(neighbor)
                queue.append(neighbor)
    return seen


def audit_shortcuts(tiles, expected):
    """Each toggle wall needs a nearby control on both sides, even in a dead end."""
    for circuit, (wall, front, back) in expected.items():
        members = [
            (p, a) for p, tile in tiles.items() for a in tile.atoms[:-2]
            if a.variables.get("redstone_id", "").strip('"') == circuit
        ]
        walls = [(p, a) for p, a in members if a.path == "/obj/effect/mapping_helpers/secret_door_creator"]
        levers = [p for p, a in members if a.path == "/obj/structure/lever"]
        require(len(members) == 3 and len(walls) == 1 and len(levers) == 2, f"Broken circuit {circuit}")
        pos, helper = walls[0]
        require(pos == wall and tiles[pos].atoms[-2].path.startswith("/turf/closed/wall/"),
                f"Secret wall missing or on wrong turf at {wall}")
        require(helper.variables.get("auto_close_delay") == "0", f"Unexpected auto-close on {circuit}")
        for side in (front, back):
            tile = tiles[side]
            require(tile.atoms[-2].path.startswith("/turf/open/floor/"), f"Missing landing at {side}")
            require(not any(a.path.startswith(("/obj/structure/table", "/obj/structure/closet",
                                               "/obj/structure/bars", "/obj/structure/rack"))
                            for a in tile.atoms), f"Obstructed landing at {side}")
            # Only the matching control should be reachable within a cardinal step.
            near = [p for p in levers if p[2] == side[2] and
                    abs(p[0] - side[0]) + abs(p[1] - side[1]) <= 1]
            require(len(near) == 1 and tiles[near[0]].atoms[-2].path.startswith("/turf/open/floor/"),
                    f"No usable lever for {circuit} at {side}")


def audit_rewards(tiles):
    """Check approaches to the two keys and guarded loot on the cave level."""
    walkable = set()
    for (x, y, z), tile in tiles.items():
        if z != 1 or not tile.atoms[-2].path.startswith("/turf/open/"):
            continue
        for a in tile.atoms[:-2]:
            if a.variables.get("density") == "0":
                continue
            if a.path.startswith(("/obj/structure/closet", "/obj/structure/table", "/obj/structure/bars",
                                  "/obj/structure/bookcase", "/obj/structure/rack", "/obj/structure/roguewindow",
                                  "/obj/structure/fluff/railing/fence", "/obj/structure/dungeon_entry")):
                break
            if a.path.startswith("/obj/structure/mineral_door") and a.variables.get("locked") == "1":
                break
        else:
            walkable.add((x, y))

    def at(pos, prefix):
        found = atom(tiles[(*pos, 1)], prefix)
        require(found is not None, f"Missing {prefix} at {pos}")
        return found

    def reach(start):
        require(start in walkable, f"Obstructed approach at {start}")
        return flood(walkable, {start})

    def beside(pos, reached):
        x, y = pos
        return any((x + dx, y + dy) in reached for dx in (-1, 0, 1) for dy in (-1, 0, 1))

    for lock_id, entrance, key, key_side, lock, lock_side in (
        ("drow", (101, 85), (106, 81), (107, 81), (108, 80), (108, 81)),
        ("zizochurchtreasure", (44, 103), (25, 111), (25, 110), (33, 94), (33, 95)),
    ):
        before = reach(entrance)
        require({key_side, lock_side} <= before, f"Key or lock for {lock_id} cannot be reached")
        require(at(key, "/obj/item/roguekey").variables.get("lockid", "").strip('"') == lock_id,
                f"Incorrect key for {lock_id}")
        lock_atom = at(lock, "/obj/structure/")
        require(lock_atom.variables.get("lockid", "").strip('"') == lock_id and
                lock_atom.variables.get("locked") == "1", f"Unsecured {lock_id} at {lock}")

    # The dowry is off the protected road. Cave generation must leave its approach intact.
    at((35, 21), "/obj/structure/closet/crate/chest/neu")
    at((35, 21), "/obj/item/roguegem/violet")
    at((35, 23), "/mob/living/simple_animal/hostile/rogue/mirespider_lurker")
    require(all((35, y) in walkable and tiles[35, y, 1].atoms[-2].path == NATURALSTONE
                for y in range(22, 31)), "Blocked nest or unstable turf under the Widow")
    require((35, 22) in reach((94, 44)), "Cannot reach the Widow from the eastern descent")
    behind_bars = (108, 76)
    require(behind_bars not in reach((101, 85)), "Free entrance to the drow cell")
    require(not beside((107, 76), reach((101, 85))), "Drow potion reachable around the cell bars")
    require(behind_bars in flood(walkable | {(108, 80)}, {(101, 85)}), "No way out of the drow cell")
    library = reach((62, 15))
    require((69, 8) in library, "No way into the tower workshop")
    # Dense bookcases block diagonal interaction through a pair of shelves.
    # A reader can reach over the low desk under the last northern bookcase.
    for x in range(62, 74):
        for y in range(7, 21):
            if not atom(tiles[x, y, 1], "/obj/structure/bookcase"):
                continue
            sides = {(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)}
            over_desk = ((x, y) == (70, 20) and (69, 19) in library
                         and atom(tiles[70, 19, 1], "/obj/structure/table") is not None)
            require(not sides.isdisjoint(library) or over_desk, f"Unreachable tower bookcase at {(x, y)}")
    require(not beside((69, 9), flood(walkable - {(66, 10)}, {(62, 15)})), "Tower bookcase bypass")
    for p in ((107, 76), (69, 9)):
        at(p, "/obj/effect/spawner/lootdrop/potion_stats")
        at(p, "/obj/structure/closet/crate/chest")
    for x in (75, 78):
        require(all((x, y) in walkable and not atom(tiles[x, y, 1], "/obj/structure/fluff/statue")
                    for y in range(9, 13)), f"Obstructed pool bank at {x}")
    # The shuttle admits a party to the caves or to the silk store, never both.
    south = at((102, 90), "/obj/structure/bars/passage")
    east = at((105, 94), "/obj/structure/bars/passage")
    require(south.path.endswith("/preopen") and east.path == "/obj/structure/bars/passage",
            "The silk gate must start down and the exit up")
    levers = [at(pos, "/obj/structure/lever") for pos in ((101, 92), (101, 89), (107, 95))]
    require(all(a.variables.get("redstone_id") == '"rhhamlet_shuttle"' for a in [south, east, *levers]),
            "Broken dyehouse counterweight")
    landing = (103, 92)
    normal = reach(landing)
    reversed_gate = flood(walkable | {(105, 94)}, {landing})
    require((102, 92) in normal and (101, 85) in flood(walkable | {(102, 90)}, {landing}),
            "Dyehouse stairs cut off from the outpost")
    require(not beside((109, 94), normal) and (108, 94) in reversed_gate and (101, 85) not in reversed_gate,
            "Dyehouse grille bypass or obstructed store")
    at((109, 94), "/obj/structure/closet/crate/chest")
    at((109, 94), "/obj/item/natural/silk")
    for pos in ((118, 78), (119, 78), (122, 78), (117, 74), (120, 74), (122, 74)):
        at(pos, "/obj/structure/bed/rogue")
    quarters = {(x, y) for x, y in walkable if x >= 116 and y <= 80}
    require((116, 78) in flood(quarters, {(121, 80)}), "Broken route between east hall and forge")
    at((122, 91), "/obj/item/roguecoin/gold/pile")
    require((122, 90) in reach((101, 85)), "Archive inaccessible from the drow shrine")
    # The road visitor can always turn back. Only the den side has a winch.
    at((10, 76), "/obj/structure/closet/crate/chest/old_crate")
    at((10, 76), "/obj/item/roguecoin/gilbranze")
    for start, chest, gem in (((22, 80), (28, 73), "yellow"), ((107, 59), (106, 63), "green")):
        at(chest, "/obj/structure/closet/crate/chest/wicker")
        at(chest, "/obj/item/roguegem/" + gem)
        require(beside(chest, reach(start)), f"Blocked gem basket at {chest}")
    require(all((19, y) in walkable for y in range(74, 79)), "West burrow passage blocked")
    gate = at((15, 76), "/obj/structure/bars/passage")
    winch = at((13, 76), "/obj/structure/lever")
    require(all(a.variables.get("redstone_id", "").strip('"') == "rhhamlet_freight"
                for a in (gate, winch)), "Freight grille circuit changed")
    require(reach((17, 76)) == {(17, 76), (16, 76)}, "Freight grille bypass or blocked landing")
    require((14, 76) in reach((22, 80)) and (17, 76) in flood(
            walkable | {(15, 76)}, {(22, 80)}), "Freight winch or route is blocked")
    # Between the two cloister aisles the eastern rooms bypass the closed grille.
    choir = {(x, y) for x, y in walkable if 114 <= x <= 124 and 54 <= y <= 64}
    crossing = flood(choir, {(114, 58)})
    require((114, 56) in crossing and (114, 56) not in flood(
            {p for p in choir if p[0] < 120}, {(114, 58)}), "Broken scriptorium detour")
    for pos, part in (((114, 57), "bars/passage"), ((122, 61), "lever"), ((118, 54), "lever")):
        control = at(pos, "/obj/structure/" + part)
        require(control.variables.get("redstone_id", "").strip('"') == "rhhamlet_choir",
                f"Wrong choir circuit at {pos}")
    # Approach the crypt from the west bank. Neither paired gate may be skipped.
    landing = (10, 107)
    for gates, target, accessible in (
        (set(), (15, 96), True),
        (set(), (17, 96), False),
        ({(16, 96)}, (19, 96), True),
        ({(16, 96)}, (21, 96), False),
        ({(16, 96), (20, 96)}, (21, 96), True),
    ):
        require((target in flood(walkable | gates, {landing})) == accessible,
                f"Check crypt gate route to {target} with {gates}")
    at((16, 107), "/obj/structure/closet/crate/chest/wicker")
    at((16, 107), "/obj/item/clothing/neck/roguetown/psicross/abyssor")
    at((14, 108), "/obj/structure/lever")
    at((13, 107), "/obj/effect/mapping_helpers/secret_door_creator")
    for x, bell in enumerate(("ferry", "mason", "keeper"), start=8):
        at((x, 109), "/obj/structure/table/finestone")
        at((x, 109), "/obj/structure/bell_common/hamlet/" + bell)
    for x, net in ((16, "cryptdungeon4"), (20, "cryptdungeon3")):
        for y in (96, 97):
            require(all((side, y) in walkable for side in (x - 1, x + 1)),
                    f"Blocked crypt gate at {x},{y}")
        for pos, part in (((x, 96), "bars/passage"), ((x, 97), "bars/passage"), ((x - 1, 95), "lever"), ((x + 1, 95), "lever")):
            control = at(pos, "/obj/structure/" + part)
            require(control.variables.get("redstone_id", "").strip('"') == net, f"Broken {net} at {pos}")


def audit_forest_rooms(tiles):
    """Keep the staircase void, but not the other gaps in the cabin floor."""
    for x in range(58, 65):
        for y in range(114, 119):
            pos = x, y, 3
            require((tiles[pos].atoms[-2].path == OPENSPACE) == (pos == (61, 115, 3)),
                    f"Check cabin floor at {pos}")
    for z in (2, 3):
        require(atom(tiles[61, 117, z], "/obj/machinery/light/rogue/candle/weak"),
                f"Missing cabin light on Z{z}")
    for p, tile in tiles.items():
        x, y, z = p
        for obj in tile.atoms[:-2]:
            if obj.path.startswith("/obj/machinery/light/rogue/candle") and "/floorcandle" not in obj.path:
                side = obj.path.split("/")[-1]
                dx = int(obj.variables.get("pixel_x", {"r": 32, "l": -32}.get(side, 0)))
                dy = int(obj.variables.get("pixel_y", 0 if side in ("l", "r") else 32))
                mount = (x + dx // 32, y + dy // 32, z)
                require((dx, dy) in ((0, 32), (0, -32), (32, 0), (-32, 0)) and mount in tiles
                        and tiles[mount].atoms[-2].path.startswith("/turf/closed/"),
                        f"Floating wall candle at {p} facing {mount}")

    for x, y, epitaph in ((10, 99, "I. The ferryman."), (14, 101, "II. The keeper."), (14, 99, "III. The mason.")):
        tile = tiles[x, y, 2]
        marker = atom(tile, "/obj/structure/gravemarker")
        require(marker and marker.variables.get("wrotesign", "").strip('"').startswith(epitaph)
                and tile.atoms[-1].path == "/area/rogue/under/dungeon/sunkenchurch",
                f"Check bell clue at {(x, y, 2)}")
    for pos, item, count in (
        ((75, 108, 2), "reagent_containers/glass/cup/wooden/crafted", 2),
        ((113, 89, 1), "roguecoin/gold/pile", 1),
        ((11, 82, 1), "paper/scroll", 1),
        ((12, 73, 1), "paper/scroll", 1),
        ((17, 74, 2), "paper/scroll", 1),
        ((20, 75, 1), "paper/scroll", 1),
        ((68, 9, 1), "paper/scroll", 1),
        ((69, 16, 2), "paper/scroll", 1),
        ((66, 14, 3), "paper/scroll", 1),
        ((76, 17, 1), "paper/scroll", 1),
        ((77, 8, 1), "paper/scroll", 1),
        ((78, 14, 2), "paper/scroll", 1),
        ((119, 61, 1), "paper/scroll", 1),
        ((124, 59, 1), "paper/scroll", 1),
        ((111, 59, 1), "paper/scroll", 1),
        ((38, 55, 2), "paper/scroll", 1),
        ((21, 64, 2), "paper/scroll", 1),
        ((70, 18, 1), "paper/scroll", 1),
        ((70, 19, 1), "paper/scroll", 1),
        ((107, 93, 2), "paper/scroll", 1),
        ((102, 95, 1), "paper/scroll", 1),
        ((108, 95, 1), "paper/scroll", 1),
        ((122, 76, 1), "paper/scroll", 1),
        ((119, 91, 1), "paper/scroll", 1),
        ((120, 91, 1), "paper/scroll", 1),
        ((13, 107, 2), "paper/scroll", 1),
        ((7, 109, 1), "paper/scroll", 1),
        ((15, 109, 1), "paper/scroll", 1),
        ((17, 94, 1), "paper/scroll", 1),
        ((24, 121, 1), "paper/scroll", 1),
        ((26, 113, 1), "paper", 1),
        ((30, 121, 1), "paper/scroll", 1),
        ((42, 118, 1), "paper/scroll", 1),
    ):
        objects = [a for a in tiles[pos].atoms if a.path == "/obj/item/" + item]
        require(atom(tiles[pos], "/obj/structure/table/") and len(objects) == count,
                f"Check table and {item} at {pos}")
        if item == "paper/scroll":
            require(objects[0].variables.get("keep_mapped_offset") == "1", f"Unpinned scroll at {pos}")

    for pos, kind in (((33, 101, 1), "money"), ((121, 85, 1), "money"), ((113, 77, 1), "materials")):
        drop = atom(tiles[pos], "/obj/effect/spawner/lootdrop/roguetown/dungeon/" + kind)
        require(drop and drop.variables == {"paired_display": "1"}, f"Check paired display at {pos}")
    for x in (108, 116):
        require(atom(tiles[x, 17, 1], "/obj/machinery/light/rogue/firebowl/standing/blue"),
                f"Missing light near the forest gate at x={x}")
    for x in range(111, 116):
        for y in (16, 17):
            tile = tiles[x, y, 1]
            require(tile.atoms[-2].path.startswith("/turf/open/floor/") and len(tile.atoms) == 2,
                    f"Blocked forest gate landing at {(x, y)}")


def audit(map_path: Path) -> None:
    tiles_by_z, size = parse_tgm(map_path)
    require(size == (128, 128, 3), f"expected 128x128x3, got {size}")
    tiles = {
        (tile.x, tile.y, tile.z): tile
        for level in tiles_by_z.values()
        for tile in level
    }

    def get(x: int, y: int, z: int = 1) -> Tile:
        return tiles[(x, y, z)]

    def turf(x: int, y: int, z: int = 1) -> str:
        found = atom(get(x, y, z), "/turf/")
        require(found is not None, f"missing turf at {(x, y, z)}")
        return found.path

    routes = widened_routes()
    dangerous = []
    for x, y in routes:
        require(turf(x, y) == NATURALSTONE, f"route turf changed at {(x, y)}: {turf(x, y)}")
        for candidate in get(x, y).atoms:
            if (
                candidate.path.startswith("/mob/")
                or "mineral_door" in candidate.path
                or "/trap/" in candidate.path
                or "lootdrop" in candidate.path
                or candidate.path.startswith("/obj/item/")
                or candidate.path.startswith(("/obj/structure/bookcase", "/obj/structure/closet",
                                              "/obj/structure/table", "/obj/structure/bars"))
                or "beartrap" in candidate.path
            ):
                dangerous.append((x, y, candidate.path))
    require(not dangerous, f"dangerous atoms on protected routes: {dangerous}")

    open_cells = {
        (x, y)
        for y in range(1, 129)
        for x in range(1, 129)
        if turf(x, y).startswith("/turf/open/")
    }
    reachable = flood(open_cells, {(73, 104)})
    reliquary = {(x, y) for x in range(109, 113) for y in (58, 59)}
    observatory = {(x, y) for y, start, end in ((14, 76, 78), (15, 75, 78), (16, 75, 78), (17, 76, 77))
                   for x in range(start, end + 1)}
    observatory.add((74, 12))
    observatory.update((x, y) for x in range(75, 79) for y in range(9, 13))
    observatory.update((x, y) for x in (76, 77) for y in (8, 13))
    require(all(turf(x, y) == "/turf/open/water/cleanshallow" for x in (76, 77) for y in (10, 11)),
            "Check the reflecting pool under the observatory")
    vestry = {(x, y) for x in range(14, 17) for y in range(106, 110)}
    hidden = reliquary | observatory | vestry
    require(open_cells - reachable == hidden, "Unexpected sealed room or bypass in the forest")
    for wall, chamber in (((113, 59), reliquary), ((74, 15), observatory), ((13, 107), vestry)):
        require(flood(open_cells | {wall}, {(73, 104)}) & hidden == chamber, f"Bad secret entrance at {wall}")

    seal = atom(get(74, 15), "/obj/effect/mapping_helpers/secret_door_creator")
    release = atom(get(75, 16), "/obj/structure/lever")
    require(seal and release and seal.variables.get("auto_close_delay") == "0" and
            seal.variables.get("redstone_id") == release.variables.get("redstone_id") == '"rhhamlet_stars"',
            "Broken observatory escape lever")
    words = []
    for ordinal, pos in (("I", (69, 16, 2)), ("II", (66, 14, 3)), ("III", (70, 19, 1))):
        scroll = atom(get(*pos), "/obj/item/paper/scroll")
        require(scroll and atom(get(*pos), "/obj/structure/table"), f"Missing observation at {pos}")
        number, _, observation = scroll.variables.get("info", "").strip('"').partition(". ")
        require(number == ordinal and observation, f"Bad observation at {pos}")
        words.append(observation.partition(".")[0].lower())
    require(" ".join(words) == seal.variables.get("open_phrase", "").strip('"'), "Observations do not open the seal")
    require(atom(get(78, 15), "/obj/structure/closet/crate/chest/neu") and
            atom(get(78, 15), "/obj/item/clothing/neck/roguetown/psicross/noc/bronze"), "Missing astronomer's case")
    for landing, exit_tile in (((22, 80), (32, 68)), ((107, 59), (98, 48))):
        require(landing in reachable and exit_tile in reachable, f"Forest passage cut off at {landing}")
    for x, y, kind in ((18, 84, "food"), (28, 73, "materials"), (106, 63, "medical"), (109, 59, "misc")):
        tile = get(x, y)
        require(atom(tile, "/obj/structure/closet/crate/chest/wicker") and
                atom(tile, "/obj/effect/spawner/lootdrop/roguetown/dungeon/" + kind),
                f"Missing forest cache or contents at {(x, y)}")
    require(atom(get(109, 59), "/obj/item/roguecoin/silver"), "Missing guaranteed cloister offering")
    for x, y, clue in ((29, 73, "rusty chain"), (113, 65, "green walk")):
        scroll = atom(get(x, y), "/obj/item/paper/scroll")
        require(scroll and clue in scroll.variables.get("info", "") and atom(get(x, y), "/obj/structure/table"),
                f"Missing tabletop clue at {(x, y)}")
    queues = [(24, y) for y in range(80, 85)] + [(x, 59) for x in range(109, 112)]
    queues.extend((12, y) for y in range(102, 107))
    for x, y in queues:
        require(len(get(x, y, 2).atoms) == 2 and turf(x, y, 2).startswith("/turf/open/floor/")
                and turf(x, y, 2) not in GENERATOR_TURFS,
                f"Forest party cannot queue at {(x, y)}")
    basket = get(22, 64, 2)
    require(atom(basket, "/obj/structure/closet/crate/chest/wicker") and
            atom(basket, "/obj/item/natural/worms"), "Missing bait at the fishing ledge")
    require(turf(24, 63, 2) == "/turf/open/water/cleanshallow" and
            turf(25, 64, 2) == "/turf/open/water/river", "Fishing ledge lost one of its fishing spots")
    for x in range(20, 23):
        for y in (60, 61):
            require(turf(x, y, 2) not in GENERATOR_TURFS and not atom(get(x, y, 2), "/obj/structure/flora/newtree"),
                    f"Tree could hide the fishing bench at {(x, y)}")
    # The grass generator can grow a tree over the toll notice from two rows away.
    for x in range(16, 20):
        for y in (72, 73):
            require(turf(x, y, 2).startswith(("/turf/open/floor/rogue/cobble",
                                             NATURALSTONE, "/turf/closed/wall/")),
                    f"Generator turf below ruined tollhouse at {(x, y)}")
    # Keep the timber walk, the lamp and the south window visible across forest seeds.
    for x, y in ([(x, 12) for x in range(55, 59)] + [(55, 10), (55, 11), (56, 10), (56, 11),
                 (58, 13), (58, 14), (68, 7), (68, 8), (69, 7), (69, 8)]):
        require(turf(x, y, 2).startswith(("/turf/open/floor/rogue/ruinedwood", NATURALSTONE,
                                         "/turf/open/floor/rogue/cobble", "/turf/open/floor/rogue/grasspurple")),
                f"Generator turf on observatory approach at {(x, y)}")
    audit_rewards(tiles)
    audit_forest_rooms(tiles)
    audit_shortcuts(tiles, {
        "rhhamlet_toll": ((25, 74, 1), (24, 74, 1), (26, 74, 1)),
        "rhhamlet_vespers": ((113, 59, 1), (114, 59, 1), (112, 59, 1)),
        "rhhamlet_ossuary": ((7, 94, 1), (7, 95, 1), (7, 93, 1)),
        "rhhamlet_archive": ((122, 86, 1), (122, 85, 1), (122, 87, 1)),
    })

    direction_delta = {1: (0, 1), 2: (0, -1), 4: (1, 0), 8: (-1, 0)}
    stair_pairs = []
    for z in (1, 2):
        for y in range(1, 129):
            for x in range(1, 129):
                stairs = [candidate for candidate in get(x, y, z).atoms if candidate.path.startswith("/obj/structure/stairs")]
                if not stairs or turf(x, y, z + 1) != OPENSPACE:
                    continue
                direction = int(stairs[0].variables.get("dir", "2"))
                dx, dy = direction_delta[direction]
                partners = [candidate for candidate in get(x + dx, y + dy, z + 1).atoms if candidate.path.startswith("/obj/structure/stairs")]
                if not partners:
                    continue
                require(int(partners[0].variables.get("dir", "2")) == direction, f"stair direction mismatch at {(x, y, z)}")
                stair_pairs.append((x, y, z, x + dx, y + dy, z + 1))
    new_stairs = {(17, 76, 1, 18, 76, 2), (22, 80, 1, 23, 80, 2), (107, 59, 1, 108, 59, 2)}
    new_stairs.update({(67, 16, 1, 67, 15, 2), (70, 12, 2, 70, 13, 3), (104, 92, 1, 105, 92, 2)})
    new_stairs.add((11, 107, 1, 12, 107, 2))
    require(len(stair_pairs) == 16 and new_stairs <= set(stair_pairs), f"Check forest stairs: {stair_pairs}")

    for name, (bounds, expected_area, expected_mobs, expected_loot, expected_keys) in MODULES.items():
        x1, y1, x2, y2 = bounds
        counts: Counter[str] = Counter()
        vertical = []
        for y in range(y1, y2 + 1):
            for x in range(x1, x2 + 1):
                for candidate in get(x, y).atoms:
                    counts["area"] += candidate.path == expected_area
                    counts["mobs"] += candidate.path.startswith("/mob/")
                    counts["loot"] += "lootdrop" in candidate.path
                    counts["keys"] += "roguekey" in candidate.path
                    if (
                        candidate.path.startswith("/obj/structure/stairs")
                        or candidate.path.startswith("/obj/structure/ladder")
                        or candidate.path == OPENSPACE
                    ):
                        vertical.append((x, y, candidate.path))
        require(counts["area"] > 0, f"{name} area is missing")
        require((counts["mobs"], counts["loot"], counts["keys"]) == (expected_mobs, expected_loot, expected_keys), f"{name} population mismatch: {dict(counts)}")
        step = "/obj/structure/stairs/stone" if name in ("Wizard Tower", "Drow Outpost", "Sunken Church") else "/obj/structure/stairs"
        expected = [(x, y, step) for x, y, z, _, _, _ in new_stairs
                    if z == 1 and x1 <= x <= x2 and y1 <= y <= y2]
        require(sorted(vertical) == sorted(expected), f"{name} has unpaired vertical atoms: {vertical}")

    path_counts: Counter[str] = Counter()
    lock_ids = set()
    key_ids = set()
    unsafe_support = []
    for tile in tiles_by_z[1]:
        tile_turf = atom(tile, "/turf/")
        require(tile_turf is not None, f"missing turf at {(tile.x, tile.y, tile.z)}")
        for candidate in tile.atoms:
            path_counts[candidate.path] += 1
            if candidate.path == "/obj/effect/decal/cleanable/blood/old":
                state = candidate.variables.get("icon_state", "").strip('"')
                require(not state.endswith("-old"),
                        f"Initialize appends a second -old at {(tile.x, tile.y, tile.z)}")
            lock_id = candidate.variables.get("lockid", "").strip('"')
            if lock_id:
                if "roguekey" in candidate.path:
                    key_ids.add(lock_id)
                elif candidate.path.startswith("/obj/structure/"):
                    lock_ids.add(lock_id)
            if (
                candidate.path.startswith("/mob/")
                or "lootdrop" in candidate.path
                or "roguekey" in candidate.path
                or candidate.path.startswith("/obj/item/roguecoin")
            ) and tile_turf.path in GENERATOR_TURFS:
                unsafe_support.append((tile.x, tile.y, candidate.path, tile_turf.path))
    locked = {
        (t.x, t.y) for t in tiles_by_z[1]
        if any(a.variables.get("locked") == "1" for a in t.atoms)
    }
    before_unlock = flood(open_cells - locked, {(73, 104)})
    for tile in tiles_by_z[1]:
        if any("roguekey" in a.path for a in tile.atoms):
            require((tile.x, tile.y) in before_unlock, f"key behind a lock at {(tile.x, tile.y)}")
    require(lock_ids == {"drow", "zizochurchtreasure"}, f"unexpected lock IDs: {sorted(lock_ids)}")
    require(key_ids == lock_ids, f"key IDs do not match locks: keys={sorted(key_ids)} locks={sorted(lock_ids)}")
    require(not unsafe_support, f"authored content on generator turfs: {unsafe_support}")
    require(path_counts["/obj/effect/landmark/quest_spawner/hard"] == 1, "expected one hard quest spawner")
    require(path_counts["/obj/effect/landmark/quest_spawner/medium"] == 1, "expected one medium quest spawner")
    require(path_counts["/obj/effect/landmark/mapGenerator/rogue/cave"] == 1, "cave generator count changed")
    require(path_counts["/obj/effect/landmark/mapGenerator/rogue/cave/spider"] == 1, "spider generator count changed")
    require(path_counts["/obj/structure/dungeon_entry/forest"] == 1, "forest dungeon entry count changed")

    trees = [
        (tile.x, tile.y, candidate.path)
        for tile in tiles_by_z[2]
        for candidate in tile.atoms
        if candidate.path in {"/obj/structure/flora/newtree", "/obj/structure/flora/newtree/hamlet"}
    ]
    tree_count = len(trees)
    occupied = {(x, y) for x, y, _ in trees}
    require(len(occupied) == tree_count, "stacked tree trunks in the Grove")
    for x, y, kind in trees:
        if kind.endswith("/hamlet"):
            require((x, y+1) in occupied and (x, y+2) in occupied,
                    f"tall tree overlaps a clearing at {(x, y)}")
    openspace_count = sum(
        candidate.path == OPENSPACE
        for tile in tiles_by_z[3]
        for candidate in tile.atoms
    )
    # The middle row is the only dry crossing. Outer rows are intentionally broken.
    # A tall tree two rows south can hide the sign or the landing.
    for x, y in ((28, 43), (30, 50)):
        for dx in (-1, 0, 1):
            for dy in (-2, -1):
                base = turf(x + dx, y + dy, 2)
                require(base not in {"/turf/open/floor/rogue/" + kind
                                     for kind in ("dirt", "grass", "grassred", "grassyel", "grasscold")},
                        f"Tree generator could cover the ford at {(x, y)}")
    for x in (32, 33):
        require(turf(x, 51, 2) == "/turf/open/water/cleanshallow"
                and all(turf(x, y, 2) == "/turf/open/water/river" for y in (50, 52)),
                f"Check shallow ford and river current at x={x}")
    for x in range(32, 36):
        require(turf(x, 85, 3) == turf(32, 85, 3) != OPENSPACE, f"broken forest bridge at x={x}")
    require(tree_count == 2928, f"surface tree count changed: {tree_count}")
    require(openspace_count == 13352, f"canopy openspace count changed: {openspace_count}")

    print(f"OK {map_path}")
    print(f"  connected_open_cells={len(reachable)} hidden={len(hidden)} protected_route_cells={len(routes)} stair_pairs={len(stair_pairs)}")
    print(f"  surface_trees={tree_count} canopy_openspace={openspace_count} locks={','.join(sorted(lock_ids))}")
    for name, (bounds, _, expected_mobs, expected_loot, expected_keys) in MODULES.items():
        print(f"  {name}: bounds={bounds} mobs={expected_mobs} loot={expected_loot} keys={expected_keys}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("map", nargs="?", type=Path, default=Path("_maps/map_files/otherz/smallforest.dmm"))
    args = parser.parse_args()
    try:
        audit(args.map)
    except AuditFailure as error:
        parser.exit(1, f"FAIL {args.map}: {error}\n")


if __name__ == "__main__":
    main()
