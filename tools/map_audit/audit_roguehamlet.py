#!/usr/bin/env python3
"""Check Rogue Hamlet's complete map stack from the repository root."""

from collections import Counter, defaultdict, deque
import json
from pathlib import Path
import re

from access_graph import has_seat_back
from audit_access import DRAIN, audit_access
from audit_economy import audit_economy
from audit_housekeeping import audit_housekeeping
from audit_hamlet_layout import audit_layout, positions
from audit_smallforest import AuditFailure, OPENSPACE, audit as audit_forest, require
from render_tgm import Tile, atom_paths, parse_tgm, placement_issue, spawn_blockers


Position = tuple[int, int, int]
Grid = dict[Position, Tile]
START = "/obj/effect/landmark/start/"
TRAVEL = "/obj/structure/fluff/traveltile"
ARRIVAL = TRAVEL + "/rockhillentrance/arrival"
FLOOR = "/turf/open/floor/"
STEPS = {1: (0, 1), 2: (0, -1), 4: (1, 0), 8: (-1, 0)}


def load(config_path: str) -> tuple[dict, Grid]:
    config = json.loads(Path(config_path).read_text(encoding="utf-8"))
    path = Path("_maps") / config["map_path"] / config["map_file"]
    levels, (width, height, depth) = parse_tgm(path)
    grid = {(t.x, t.y, t.z): t for level in levels.values() for t in level}
    require(len(grid) == width * height * depth, f"{path}: incomplete rectangle")
    require(len(config["traits"]) == depth, f"{path}: z-level count differs from traits")
    for z, traits in enumerate(config["traits"], 1):
        require(bool(traits.get("Up")) == (z < depth), f"{path}: invalid Up on z{z}")
        require(bool(traits.get("Down")) == (z > 1), f"{path}: invalid Down on z{z}")
    return config, grid


def audit_roads(maps: dict[str, Grid]) -> None:
    destinations = defaultdict(list)
    connections = []
    for name, grid in maps.items():
        for pos, tile in grid.items():
            for atom in tile.atoms:
                if not atom.path.startswith(TRAVEL):
                    continue
                here = atom.variables.get("aportalid", "").strip('"')
                there = atom.variables.get("aportalgoesto", "").strip('"')
                label = f"{name} {pos}"
                if name == "roguehamlet.dmm":
                    require(not atom.path.startswith((TRAVEL + "/bandit", TRAVEL + "/wretch"))
                            and not here.startswith(("bandit", "wretch")), f"{label}: camp link in town")
                if here:
                    destinations[here].append((label, there))
                if atom.path == ARRIVAL:
                    require(here and not there, f"{label}: arrival must be one-way")
                else:
                    require(there, f"{label}: missing travel destination")
                    connections.append((label, here, there))
                if atom.path == TRAVEL and name != "CentCom.dmm":
                    require(atom.variables.get("watchable") == "0", f"{label}: public road marked secret")
                if name in ("roguehamlet.dmm", "smallforest.dmm"):
                    require(tile.atoms[-2].path.startswith(FLOOR), f"{label}: unsafe landing")
                    require(all(a.path.startswith(TRAVEL) for a in tile.atoms[:-2]), f"{label}: occupied landing")

    for address in ("banditexit", "banditexit2", "banditexit3", "wretchout1", "wretchout2", "wretchtradeout"):
        sites = destinations.get(address)
        require(sites and all(label.startswith("smallforest.dmm ") for label, _ in sites),
                f"{address} must land in the Grove")
    for label, here, there in connections:
        matches = destinations.get(there, [])
        require(matches, f"{label}: no destination for {there}")
        for target, back in matches:
            require(target != label and back == here, f"{label}: inconsistent return from {target}")
    require(any(t.x == 128 and t.y == 43 and t.z == 2 and a.variables.get("aportalid") == '"grove_west"'
                for t in maps["smallforest.dmm"].values() for a in t.atoms),
            "The compass uses the west road landing at (128,43,2)")
    require(len(destinations["RockhillRandom"]) == 4, "Expected four random arrival points")
    print(f"  travel_tiles={len(connections)} active_destinations={len(destinations)}")


def audit_encounters() -> None:
    """Catch crowded templates slipping back into the approach, including hallways."""
    generator = Path("code/controllers/subsystem/dungeon_generator.dm").read_text(encoding="utf-8")
    rule = generator.split("var/static/list/crowded = list(", 1)[1].split(")", 1)[0]
    deferred = set(re.findall(r"/datum/map_template/dungeon/[\w/]+", rule))
    expected = set()
    root = Path("code/datums/dungeon_generator/dungeon_templates")
    for file in root.rglob("*.dm"):
        source = file.read_text(encoding="utf-8-sig")
        for group in re.split(r"(?m)^/datum/map_template/dungeon/", source)[1:]:
            name = group.splitlines()[0]
            match = re.search(r'(?m)^\s*mappath = "([^"]+)"', group)
            if not match or "(" in name or not name.startswith(("room/", "hallway/")):
                continue
            levels, (width, height, _) = parse_tgm(Path(match[1]))
            count = sum(atom.path.startswith("/mob/living/") for level in levels.values()
                        for tile in level for atom in tile.atoms)
            if width * height < 900 and count >= 4:
                expected.add("/datum/map_template/dungeon/" + name)
    require(expected and deferred == expected, f"Update Hamlet encounter list: {deferred ^ expected}")
    print(f"  smaller crowded templates deferred={len(expected)}")


def audit_gallery() -> None:
    from access_graph import City
    from audit_dungeon_routes import WALK

    source = Path("_maps/dungeon_generator/room/hamlet_vigil.dmm")
    levels, size = parse_tgm(source)
    require(tuple(size) == (15, 15, 2), "Unexpected vigil bounds")
    expected = {(1, 8, 1): "west", (15, 8, 1): "east", (8, 1, 1): "south", (8, 15, 1): "north"}
    ports = {}
    guards = []
    helper = "/obj/effect/dungeon_directional_helper/"
    for level in levels.values():
        for tile in level:
            pos = (tile.x, tile.y, tile.z)
            things = [a.path for a in tile.atoms[:-2]]
            for thing in things:
                if thing.startswith(helper):
                    ports[pos] = thing[len(helper):]
                if thing.startswith("/mob/living/"):
                    guards.append(pos)
                if thing.startswith("/obj/item/"):
                    require(any(t.startswith(("/obj/structure/table", "/obj/structure/closet")) for t in things),
                            f"Loose {thing} in vigil at {pos}")
    require(ports == expected, f"Vigil connections changed: {ports}")
    require(len(set(guards)) == len(guards) == 5, "Incorrect vigil population")
    hall = City(source)
    seat, back = (10, 5, 1), (10, 6, 1)
    require(back in hall.denied[seat] and seat in hall.denied[back] and (9, 5, 1) in hall.adjacent[seat],
            "Check movement across the backs of the pews")
    destinations = set(ports) | {(8, 8, 1), (8, 13, 2), (4, 4, 2), (8, 3, 2), (13, 7, 2)}
    for start in ports:
        reached = hall.search(start, **WALK).keys() & hall.search(start, reverse=True, **WALK).keys()
        require(destinations <= reached, f"Vigil from {start}: unreachable {destinations - reached}")
    print(f"  vigil exits={len(ports)} guards={len(guards)} gallery=connected")


def audit_supper() -> None:
    root = Path("_maps/dungeon_generator/hallway")

    def hallway(name):
        levels, size = parse_tgm(root / name)
        require(tuple(size) == (10, 4, 2), f"Incorrect bounds for {name}")
        return {(t.x, t.y, t.z): t for level in levels.values() for t in level}

    before = hallway("Malphpiece5.dmm")
    after = hallway("hamlet_supper.dmm")

    def inventory(grid):
        return Counter(a.path for tile in grid.values() for a in tile.atoms
                       if not a.path.startswith("/obj/structure/table/"))

    require(inventory(before) == inventory(after), "Dining hall contents changed")
    for pos, tile in after.items():
        x, y, z = pos
        things = atom_paths(tile)
        if z == 1 or y != 3:
            require(tile.atoms == before[pos].atoms, f"Dining passage changed at {pos}")
        elif x in (2, 9):
            chair = tile.atoms[0]
            require(chair.path == "/obj/item/chair/rogue/fancy"
                    and chair.variables.get("dir") == ("4" if x == 2 else "8"), f"Seat turned at {pos}")
        elif 3 <= x <= 8:
            items = [a for a in tile.atoms if a.path.startswith("/obj/item/")]
            require("/obj/structure/table/wood/fancy/red" in things
                    and len(items) == (2 if x == 6 else 1), f"Incorrect settings at {pos}")
            if x == 6:
                require({a.variables.get("pixel_x") for a in items} == {"-7", "7"}, "Drink overlap")
    print("  supper seats=2 settings=6 clear_aisle=10")


def audit_ferry(grid: Grid) -> None:
    """The upper deck is optional. Only the small pantry needs the spoken line."""
    from audit_smallforest import flood

    upper = {p[:2]: t for p, t in grid.items() if p[2] == 2}
    ladders = {(4, 7), (11, 7)}
    for z in (1, 2):
        found = {p[:2] for p, t in grid.items() if p[2] == z and "/obj/structure/ladder" in atom_paths(t)}
        require(found == ladders, f"Ferry ladder mismatch on level {z}")
    aisle = set()
    for pos, tile in upper.items():
        floor = tile.atoms[-2].path
        things = atom_paths(tile)
        if pos[0] in (1, 13) or pos[1] in (1, 13):
            require(floor in {OPENSPACE, "/turf/closed/mineral/rogue/bedrock"} and len(tile.atoms) == 2,
                    f"Unexpected ferry exit at {pos}")
        if floor.startswith(FLOOR) and not any(p.startswith(("/obj/structure/table", "/obj/structure/closet",
                                                             "/obj/structure/bed")) for p in things):
            aisle.add(pos)
        for thing in things:
            require(not thing.startswith(("/mob/", "/obj/effect/dungeon_directional_helper/")),
                    f"Unexpected spawn on ferry deck at {pos}")
            if thing.startswith("/obj/item/"):
                require(any(t.startswith(("/obj/structure/table", "/obj/structure/closet", "/obj/structure/bed"))
                            for t in things), f"Loose {thing} on ferry deck at {pos}")
    door = upper[7, 4].atoms[0]
    latch = upper[6, 3].atoms[0]
    require(door.path == "/obj/effect/mapping_helpers/secret_door_creator" and latch.path == "/obj/structure/lever"
            and door.variables.get("redstone_id") == latch.variables.get("redstone_id") == '"ferryman"'
            and door.variables.get("auto_close_delay") == "0", "Check ferry latch and wall")
    phrase = door.variables.get("open_phrase", "").strip('"')
    require(phrase == "still waters carry us home", "Check ferry call")
    for x, line in ((3, "still waters"), (11, "carry us home")):
        require(line in upper[x, 4].atoms[0].variables.get("desc", "").lower(), f"Missing ferry board at {x}")
    for x in range(3, 12):
        require(any(a.path == "/obj/structure/fluff/railing/border" and a.variables.get("dir") == "1"
                    for a in upper[x, 7].atoms), f"Missing ferry railing at {x}")
    for start in ladders:
        reached = flood(aisle, {start})
        require(ladders | {(3, 5), (11, 5), (7, 6), (7, 5)} <= reached, f"Ferry walk blocked from {start}")
        require((7, 3) not in reached and (7, 3) in flood(aisle | {(7, 4)}, {start}),
                f"Check ferry pantry access from {start}")


def audit_compact_rooms() -> None:
    from audit_smallforest import audit_shortcuts, flood

    for kind, enemies in (("ossuary", 2), ("spinners", 2), ("cistern", 3), ("archive", 2), ("spring", 1),
                          ("carillon", 1), ("causeway", 2)):
        fork = kind in ("carillon", "causeway")
        side = 13 if fork else 10
        mid = side // 2 + 1
        entries = {(1, mid): "west", (mid, side): "north", (mid, 1): "south", (side, mid): "east"}
        path = Path(f"_maps/dungeon_generator/room/hamlet_{kind}.dmm")
        levels, size = parse_tgm(path)
        grid = {(t.x, t.y, t.z): t for level in levels.values() for t in level}
        require(tuple(size) == (side, side, 2) and len(grid) == 2 * side**2, f"Bad room bounds in {kind}")
        walkable = set()
        exits = {}
        guards = []
        for (x, y, z), tile in grid.items():
            things = [a.path for a in tile.atoms[:-2]]
            floor = tile.atoms[-2].path
            if z == 2:
                if kind == "causeway":
                    continue
                require(not things and floor in {OPENSPACE, "/turf/closed/mineral/rogue/bedrock"},
                        f"Unexpected upper floor in {kind}")
                continue
            if floor.startswith(FLOOR) and (not things or kind == "causeway" and things == ["/obj/structure/ladder"]):
                walkable.add((x, y))
            if x in (1, side) or y in (1, side):
                if (x, y) not in entries:
                    require(floor.startswith("/turf/closed/"), f"Open edge in {kind} at {(x, y)}")
            for thing in things:
                if thing.startswith("/obj/effect/dungeon_directional_helper/"):
                    require(len(things) == 1 and floor.startswith(FLOOR), f"Blocked exit in {kind}")
                    exits[x, y] = thing.rsplit("/", 1)[-1]
                    walkable.add((x, y))
                if thing.startswith("/mob/"):
                    guards.append((x, y))
                if thing.startswith("/obj/item/"):
                    shelved = thing.startswith("/obj/item/book/") and "/obj/structure/bookcase" in things
                    require(shelved or any(t.startswith(("/obj/structure/table", "/obj/structure/closet")) for t in things),
                            f"Loose {thing} in {kind} at {(x, y)}")
        require(exits == entries, f"Offset mismatch in {kind}")
        require(len(guards) == len(set(guards)) == enemies, f"Encounter changed in {kind}")
        require(set(entries) <= flood(walkable, {(mid, 1)}), f"Isolated entrance in {kind}")
        if fork:
            for sign in (-1, 1):
                aisle = {p for p in walkable if (p[0] - mid) * sign >= 0}
                require((mid, side) in flood(aisle, {(mid, 1)}), f"Missing bypass in {kind} on side {sign}")
        if kind == "causeway":
            audit_ferry(grid)
        if kind in ("ossuary", "archive"):
            circuit, row = ("sacristy", 8) if kind == "ossuary" else ("folio", 3)
            audit_shortcuts(grid, {circuit: ((4, row, 1), (3, row, 1), (5, row, 1))})
            require((3, row) not in flood(walkable, {(6, 6)}), f"Open {kind} stash")
            require((3, row) in flood(walkable | {(4, row)}, {(6, 6)}), f"Sealed {kind} stash")
        if kind == "spring":
            require((8, 3) in flood(walkable, {(6, 6)}), "No dry approach to the forager's creel")
        print(f"  {kind} exits={len(exits)} creatures={len(guards)}")


def audit_dungeon(dungeon: Grid, city: Grid, forest: Grid) -> None:
    from audit_smallforest import audit_shortcuts, flood

    separator = "/turf/closed/dungeon_void/separator"
    boundary = {p for p, t in dungeon.items() if separator in atom_paths(t)}
    require(boundary == {(130, y, z) for y in range(1, 201) for z in (1, 2)}, "Dungeon boundary breached")
    exits = Counter()
    for pos, tile in dungeon.items():
        for atom in tile.atoms:
            if atom.path == "/obj/structure/dungeon_exit":
                exit_id = atom.variables.get("dungeon_id", "").strip('"')
                require((pos[0] < 130) == (exit_id == "hamlet"), f"Wrong branch at {pos}")
                exits[exit_id] += 1
    require(exits == {"hamlet": 1, "forest": 1}, f"Incorrect dungeon exits: {exits}")
    # find_soulmate accepts only an exact dungeon_void in front of a helper.
    # Preserve all four city sockets and both forest sockets, including the
    # clear upper level that is occupied by a generated two-storey template.
    sockets = {
        (92, 107): "west", (106, 107): "east", (99, 114): "north", (99, 100): "south",
        (153, 40): "west", (160, 47): "north",
    }
    directions = {"west": (-1, 0), "east": (1, 0), "north": (0, 1), "south": (0, -1)}
    actual = Counter((p, a.path.rsplit("/", 1)[-1]) for p, t in dungeon.items() for a in t.atoms
                     if a.path.startswith("/obj/effect/dungeon_directional_helper/"))
    require(actual == Counter(((*p, 1), direction) for p, direction in sockets.items()),
            f"Unexpected dungeon growth directions: {actual}")
    openings = {p: a.variables["opening_group"] for p, t in dungeon.items() for a in t.atoms
                if "opening_group" in a.variables}
    expected = {(*p, 1): "/datum/map_template/dungeon/room/hamlet"
                for p, direction in sockets.items() if direction == "north"}
    require(openings == expected, f"Incorrect reserved dungeon rooms: {openings}")
    for x, y, _ in expected:
        for i in range(x - 6, x + 7):
            for j in range(y + 1, y + 34):
                for z in (1, 2):
                    tile = dungeon[i, j, z]
                    require(len(tile.atoms) == 2 and tile.atoms[-2].path == "/turf/closed/dungeon_void",
                            f"Blocked opening room at {(i, j, z)}")
    for x, y in ((97, 108), (158, 41)):
        for i, supply in enumerate(["/obj/item/reagent_containers/glass/bottle/waterskin"]
                                   + ["/obj/item/flashlight/flare/torch"] * 3):
            p = (x + i, y, 1)
            tile = dungeon[p]
            items = [a.path for a in tile.atoms if a.path.startswith("/obj/item/")]
            require(items == [supply] and "/obj/structure/table/wood" in atom_paths(tile)
                    and tile.atoms[-2].path.startswith(FLOOR), f"Incorrect dungeon supplies at {p}")
    for (x, y), direction in sockets.items():
        dx, dy = directions[direction]
        for z in (1, 2):
            tile = dungeon[x + dx, y + dy, z]
            require(tile.atoms[-2].path == "/turf/closed/dungeon_void",
                    f"Insufficient clearance beyond socket {(x, y, z)}")
    open_floor = {(x, y) for (x, y, z), tile in dungeon.items() if z == 1
                  and tile.atoms[-2].path.startswith(FLOOR)
                  and not any(a.path.startswith(("/obj/structure/table", "/obj/structure/closet",
                                                 "/obj/structure/roguetent")) for a in tile.atoms)}
    for west, landing in ((True, (99, 113)), (False, (160, 46))):
        reachable = flood(open_floor, {landing})
        targets = {p for p in sockets if (p[0] < 130) == west}
        if not west:
            targets |= {(160, 33), (160, 30), (170, 30), (170, 40), (167, 40)}
        require(landing in open_floor and targets <= reachable, f"Isolated dungeon paths: {targets - reachable}")
        require(all((x < 130) == west for x, y in reachable), "Dungeon branches joined")
    audit_shortcuts(dungeon, {
        "rhhamlet_vestry": ((102, 102, 1), (101, 102, 1), (103, 102, 1)),
        "rhhamlet_sluice": ((163, 34, 1), (162, 34, 1), (164, 34, 1)),
    })
    for branch, grid in (("hamlet", city), ("forest", forest)):
        entries = [p for p, t in grid.items() if f"/obj/structure/dungeon_entry/{branch}" in atom_paths(t)]
        require(len(entries) == 1, f"Expected one entrance for {branch}: {entries}")
        x, y, z = entries[0]
        for offset in range(4):  # dungeon_entry.bound_width is 128 pixels
            tile = grid[x + offset, y, z]
            require(tile.atoms[-2].path.startswith(FLOOR), f"{branch}: gate extends into a wall")
            require(not any(a.path.startswith(("/obj/structure/bed", START)) for a in tile.atoms),
                    f"{branch}: gate overlaps a bed or start")


def audit_city(city: Grid) -> None:
    # Approximate access before generation. Count doors as passable only with
    # their keys. Verify the basement routes and the two cells separately.
    walkable, ladders, stairs, locks = set(), set(), {}, {}
    barriers = defaultdict(set)
    starts = defaultdict(list)
    blocked = ("/obj/structure/roguewindow", "/obj/structure/table",
               "/obj/structure/flora/newtree", "/obj/structure/closet", "/obj/structure/fermentation_keg",
               "/obj/structure/underworld/barrier", "/obj/machinery/light/rogue/cauldron",
               "/obj/structure/rack/rogue/big", "/obj/structure/dungeon_entry")
    for pos, tile in city.items():
        x, y, z = pos
        turf = tile.atoms[-2].path
        # The closed wall below lays an automatic floor when initialized.
        auto_floor = (turf == OPENSPACE and z > 1
                      and city[x, y, z - 1].atoms[-2].path.startswith("/turf/closed/wall/"))
        # A lowered drawbridge spans otherwise empty water/air tiles.
        bridge = any(a.path.startswith("/obj/structure/floordoor/gatehatch") for a in tile.atoms)
        # Bronze pipes and floor grilles are platforms, not upright bars.
        upright_bars = any(a.path.startswith("/obj/structure/bars")
                           and not a.path.startswith(("/obj/structure/bars/pipe", "/obj/structure/bars/grille"))
                           for a in tile.atoms)
        if (turf.startswith(FLOOR) or auto_floor or bridge) and not upright_bars and not any(
                a.path.startswith(blocked) for a in tile.atoms):
            walkable.add(pos)
        for atom in tile.atoms[:-2]:
            path = atom.path
            if path.startswith(START):
                starts[path.removeprefix(START)].append(pos)
            elif path.startswith("/obj/structure/ladder"):
                ladders.add(pos)
            elif path.startswith("/obj/structure/stairs"):
                stairs[pos] = int(atom.variables.get("dir", "2"))
            elif path.startswith("/obj/structure/mineral_door") and atom.variables.get("locked") in ("1", "TRUE"):
                locks[pos] = atom.variables.get("lockid", "").strip('"')
            elif has_seat_back(path) or path.startswith(("/obj/structure/fluff/railing", "/obj/structure/fluff/statue")):
                heading = int(atom.variables.get("dir", "2"))
                if has_seat_back(path):
                    heading = {1: 2, 2: 1, 4: 8, 8: 4}.get(heading)
                if heading in STEPS:
                    dx, dy = STEPS[heading]
                    neighbor = (x + dx, y + dy, z)
                    barriers[pos].add(neighbor)
                    barriers[neighbor].add(pos)

    links = defaultdict(set)
    for x, y, z in ladders:
        pair = {(x, y, z - 1), (x, y, z + 1)} & ladders
        require(pair, f"Unpaired ladder at {(x, y, z)}")
        links[x, y, z].update(pair)
    # Decorative steps (e.g. at the throne) have no partner. Real stairs
    # transition to a step one tile forward with the same direction.
    for (x, y, z), direction in stairs.items():
        dx, dy = STEPS[direction]
        upper = (x + dx, y + dy, z + 1)
        if stairs.get(upper) == direction:
            require(city[x, y, z + 1].atoms[-2].path == OPENSPACE, f"Covered stair at {(x, y, z)}")
            links[x, y, z].add(upper)
            links[upper].add((x, y, z))

    def flood(keys=None):
        square = (67, 56, 2)
        seen = {square}
        queue = deque(seen)
        while queue:
            p = queue.popleft()
            x, y, z = p
            neighbors = {(x + dx, y + dy, z) for dx, dy in STEPS.values()} | links.get(p, set())
            for q in neighbors - barriers.get(p, set()):
                if q in seen or q not in walkable:
                    continue
                if keys is not None and q in locks and locks[q] not in keys:
                    continue
                seen.add(q)
                queue.append(q)
        return seen

    require(not starts.get("dt/courtslave"), "Enslaved Adventurer is disabled on Hamlet")
    for role, minimum in {"sapprentice": 2, "courtagent": 2, "lunatic": 1, "prisonerr": 2,
                          "monk": 4, "templar": 2, "wapprentice": 2, "vanguard": 4, "guardsman": 4,
                          "manorguardsman": 4, "knight": 2, "squire": 2,
                          "mercenary": 7, "warden": 4, "villager": 5}.items():
        require(len(starts[role]) >= minimum, f"Missing {role} starts")
    landmarks = defaultdict(list)
    for pos, tile in city.items():
        for atom in tile.atoms:
            if atom.path.startswith("/obj/effect/landmark/"):
                landmarks[atom.path.removeprefix("/obj/effect/landmark/")].append(pos)
    require(len(landmarks["observer_start"]) == 1, "Missing or duplicate observer start")
    require(len(landmarks["latejoin"]) >= 8, "Missing arrival points on the ship")
    # Some consoles sit on walls. Check the service side, not just adjacency.
    for (x, y, z), name, direction in (
        ((52, 104, 2), "escrow/tailor", 1), ((54, 90, 2), "escrow", 1),
        ((60, 102, 3), "goldface", 1), ((52, 140, 3), "steward", 2),
        ((76, 159, 2), "ministry_bureau", 2),
    ):
        dx, dy = STEPS[direction]
        lane = (x + dx, y + dy, z)
        require(any(a.path == "/obj/structure/roguemachine/" + name
                    and a.variables.get("delivery_dir") == str(direction) for a in city[x, y, z].atoms),
                f"Check delivery direction for {name}")
        require(lane in walkable and not any(a.path.startswith("/obj/structure/bed") for a in city[lane].atoms),
                f"Check {name} delivery tile at {lane}")
    require(landmarks["deaths_door/exit"], "Missing cemetery exit")
    # A random tree here can seal one leaf even when the other one opens.
    for y in (144, 145):
        for x in range(98, 103):
            lane = city[x, y, 2].atoms
            require(lane[-2].path == "/turf/open/floor/rogue/cobblerock"
                    and not any(a.path.startswith("/obj/effect/spawner/roguemap/tree") for a in lane),
                    f"Check cemetery gate approach at {(x, y, 2)}")
    all_starts = [p for group in starts.values() for p in group]
    require(len(set(all_starts)) == len(all_starts), "Overlapping city starts")
    arrivals = landmarks["latejoin"] + landmarks["deaths_door/exit"] + landmarks["observer_start"]
    missing = set(all_starts + arrivals) - flood()
    require(not missing, f"Isolated city starts: {missing}")
    public = flood(set())
    # The salt camp roads require TRAIT_DUNGEONMASTER_LABOR_CAMP even
    # on foot. Their approaches must serve both a new guard and an escort
    # bringing a released prisoner back through the normal town doors.
    escort = flood({"dungeon", "garrison", "walls", "manor", "armory"})
    for role in ("dungeoneer", "prisonerr"):
        require(starts[role] and set(starts[role]) <= escort, f"No guard route for {role}")
    require(not set(starts["prisonerr"]) & public, "Unsecured prison cell")
    for (x, y, z), tile in city.items():
        for atom in tile.atoms[:-2]:
            if atom.path == TRAVEL + "/dungeoneer":
                require((x, y, z) in escort, f"Salt camp road unreachable for its guard at {(x, y, z)}")
            elif atom.path == TRAVEL and (x, y, z) == DRAIN:
                # The culvert is reached through shallow water. audit_access
                # verifies both directions without using the locked clinic.
                require(atom.variables.get("aportalid") == '"EscapeDieTroyt2"', "Wrong culvert endpoint")
            elif atom.path.startswith((TRAVEL, "/obj/effect/landmark/quest_spawner/")):
                require((x, y, z) in public, f"No public route to {atom.path} at {(x, y, z)}")
            elif atom.path in ("/obj/structure/dungeon_entry/hamlet", "/obj/structure/roguemachine/contractledger"):
                require((x, y - 1, z) in public, f"No public access in front of {atom.path} at {(x, y, z)}")
    for roles, keys in [(("nightmaiden", "nightman"), {"nightmaiden", "nightman"}),
                        (("orthodoxist", "absolver", "puritan"), {"inquisition"}),
                        (("warden",), {"warden", "walls"}), (("jester",), {"manor", "servant", "garrison"})]:
        reached = flood(keys)
        for role in roles:
            require(starts[role] and set(starts[role]) <= reached, f"No keyed route from {role} to market")
    print(f"  city_starts={len(all_starts)} city_ladders={len(ladders)}")


def audit_guarded_loot(city: Grid, forest: Grid):
    """Check treasure distribution in the authored levels only."""
    loot = "/obj/effect/spawner/lootdrop/"
    chest = "/obj/structure/closet/"
    # Keep a fixed gem in a container beside each of the six new named guardians.
    for grid, guards in (
        (city, (
            ((18, 126, 1), (18, 125, 1), "yellow"),
            ((83, 39, 1), (88, 41, 1), "blue"),
            ((117, 181, 5), (117, 182, 5), "yellow"),
        )),
        (forest, (
            ((25, 56, 1), (26, 55, 1), "blue"),
            ((93, 77, 1), (94, 76, 1), "violet"),
            ((50, 57, 2), (50, 55, 2), "yellow"),
        )),
    ):
        for guard, cache, color in guards:
            tile = grid[guard]
            require(len(tile.atoms) == 3 and tile.atoms[0].path.startswith("/mob/living/")
                    and tile.atoms[-2].path.startswith(FLOOR), f"Invalid boss placement at {guard}")
            contents = atom_paths(grid[cache])
            require(any(k.startswith(chest) for k in contents) and "/obj/item/roguegem/" + color in contents,
                    f"Missing guarded prize at {cache}")

    for name, grid, expected in (("city", city, (176, 114)), ("forest", forest, (159, 100))):
        spawners = Counter()
        for pos, tile in grid.items():
            drops = [a for a in tile.atoms if a.path.startswith(loot)]
            if not drops:
                continue
            spawners[pos] = len(drops)
            things = atom_paths(tile)
            floor, area = tile.atoms[-2:]
            require(floor.path.startswith(FLOOR), f"{name} loot without floor at {pos}")
            require(not any(k.startswith(("/mob/", "/obj/structure/stairs", "/obj/structure/ladder",
                                          "/obj/structure/mineral_door", TRAVEL)) for k in things),
                    f"{name} loot on occupied tile at {pos}")
            if any(k.startswith(chest) for k in things):
                require(len(drops) <= 5, f"{name} overloaded cache at {pos}")
                continue
            require(len(drops) == 1, f"{name} overlapping displays at {pos}")
            if any(k.startswith(("/obj/structure/table", "/obj/structure/rack")) for k in things):
                continue
            # A few cave salvage sites and wild herbs have no furniture.
            wild = area.path.startswith("/area/rogue/under/cave") or (
                drops[0].path == loot + "potion_ingredient/herb"
                and area.path in ("/area/rogue/outdoors/mountains", "/area/rogue/outdoors/woods")
            )
            require(wild, f"{name} unsupported loot at {pos}")
        counts = sum(spawners.values()), len(spawners)
        require(counts == expected, f"{name} loot spawners and locations {counts}, expected {expected}")
        print(f"  {name} loot_spawners={counts[0]} loot_tiles={counts[1]}")


def main():
    config, city = load("_maps/roguehamlet.json")
    maps = {config["map_file"]: city}
    for path in config["other_z"]:
        other, grid = load(path)
        require(other["map_file"] not in maps, f"Repeated map: {path}")
        maps[other["map_file"]] = grid
    forest = maps["smallforest.dmm"]
    adjustment = Path("_maps/map_files/roguetown/otherz/map_adjustment_roguehamlet.dm").read_text(encoding="utf-8")
    dungeon_cfg = re.search(r'dungeon_config\s*=\s*"([^"]+)"', adjustment)
    require(dungeon_cfg, "Hamlet must use its own dungeon")
    _, dungeon = load(dungeon_cfg[1])
    for name, grid in (("city", city), ("forest", forest), ("dungeon", dungeon)):
        for pos, tile in grid.items():
            require(not placement_issue(tile), f"{name} {pos}: invalid item placement")
            if any(a.path.startswith(START) for a in tile.atoms):
                require(not spawn_blockers(tile), f"{name} {pos}: blocked spawn")
    # CentCom is compiled in, so it is absent from other_z. Its camp must
    # have a working pair for each of the two guard routes and the culvert.
    base, _ = parse_tgm(Path("_maps/map_files/generic/CentCom.dmm"))
    maps["CentCom.dmm"] = {(t.x, t.y, t.z): t for level in base.values() for t in level}
    hall = maps["advspawnhamlet.dmm"]
    seats = 0
    for pos, tile in hall.items():
        starts = [a for a in tile.atoms if a.path.startswith(START)]
        if starts:
            require(len(starts) == 1 and starts[0].path == START + "adventurerlate/hamlet",
                    f"Unexpected or stacked dream start at {pos}")
            require(len(tile.atoms) == 3 and tile.atoms[-2].path.startswith(FLOOR),
                    f"Obstructed dream start at {pos}")
            seats += 1
    require(seats >= 50, "Insufficient dream starts for 40 refugees and 10 adventurers")
    print(f"  dream_starts={seats}")
    audit_layout(positions(city))
    audit_housekeeping(city)
    audit_city(city)
    audit_access()
    audit_roads(maps)
    audit_dungeon(dungeon, city, forest)
    audit_encounters()
    audit_compact_rooms()
    audit_supper()
    audit_gallery()
    audit_economy(city, forest)
    audit_guarded_loot(city, forest)
    audit_forest(Path("_maps/map_files/otherz/smallforest.dmm"))
    print("OK Rogue Hamlet")


if __name__ == "__main__":
    try:
        main()
    except AuditFailure as error:
        raise SystemExit(f"FAIL: {error}")
