"""Walkability and key acquisition for Rogue Hamlet and Rockhill.

The DMM input is a conservative preview. A dump after Initialize can replace
it to account for generated floors, containers and actual DM type defaults.
All coordinates and links are local to the city map.
"""
from __future__ import annotations

import csv
import json
import re
from collections import defaultdict, deque
from functools import lru_cache
from pathlib import Path

from render_tgm import parse_tgm


Position = tuple[int, int, int]
STEP = {1: (0, 1), 2: (0, -1), 4: (1, 0), 8: (-1, 0)}
STRUCT = "/obj/structure/"
DOOR = STRUCT + "mineral_door"
CHEST = STRUCT + "closet"
BARS = STRUCT + "bars"
WINDOW = STRUCT + "roguewindow"
GATE = STRUCT + "gate"
HATCH = STRUCT + "floordoor"
WINCH = STRUCT + "winch"
LEVER = STRUCT + "lever"
KEY = "/obj/item/roguekey"
RING = "/obj/item/storage/keyring"
AIR = "/turf/open/transparent/openspace"
WALL = "/turf/closed/wall/"
WATER = "/turf/open/water"
FLOOR = "/turf/open/floor"
LOCKED = (DOOR, CHEST)
FIXTURES = LOCKED + (BARS, WINDOW, GATE, HATCH, WINCH, LEVER, STRUCT + "plasticflaps", STRUCT + "secret_wall_controller")
STATIC_SOLID = (
    STRUCT + "flora/newtree", STRUCT + "flora/roguetree", STRUCT + "flora/roguegrass/bush/wall",
    STRUCT + "dungeon_entry", STRUCT + "roguerock", STRUCT + "underworld/barrier",
    STRUCT + "bookcase", STRUCT + "roguemachine/vaultbank",
    STRUCT + "rack/rogue/big", STRUCT + "fermentation_keg", "/obj/machinery/light/rogue/cauldron",
)
STATIC_CLIMB = (STRUCT + "table", CHEST + "/crate", "/obj/machinery/light/rogue/firebowl")


def has_seat_back(kind):
    # Crossing the back of a wooden chair knocks it down and cancels the
    # move. This audit requires a route that keeps the furniture intact.
    return (kind.startswith(STRUCT + "chair/bench")
            or (kind.startswith(STRUCT + "chair/wood/rogue")
                and not kind.startswith(STRUCT + "chair/wood/rogue/throne")))

def scalar(value):
    """Literal initial values only. Unresolved expressions remain readable."""
    if value in ("NORTH", "SOUTH", "EAST", "WEST"):
        return {"NORTH": 1, "SOUTH": 2, "EAST": 4, "WEST": 8}[value]
    if value in ("1", "TRUE"):
        return 1
    if value in ("0", "FALSE"):
        return 0
    if value == "null":
        return None
    if value.isnumeric():
        return int(value)
    return value.strip('"')


class Defaults:
    """Resolve the key-bearing subtypes used on these maps from the DM tree."""

    def __init__(self):
        self.by_type = defaultdict(dict)
        for file in (
            "items/rogueitems/keys.dm", "items/rogueitems/keyrings.dm",
            "structures/mineral_doors.dm", "structures/crates_lockers/closets.dm",
            "structures/crates_lockers/roguetown.dm", "structures/roguetown/redstone.dm",
            "structures/roguetown/gate.dm", "structures/fluff.dm", "structures/roguewindow.dm",
        ):
            lines = (Path("code/game/objects") / file).read_text(encoding="utf-8-sig").splitlines()
            kind = ""
            for line in lines:
                line = line.partition("//")[0].rstrip()
                if line.startswith("/"):
                    kind = line if "(" not in line else ""
                elif kind:
                    var = re.fullmatch(r"\t(?:var/)?(\w+)\s*=\s*(.+)", line)
                    if var and var[1] in (
                        "keylock", "locked", "lockid", "lockhash", "masterkey", "keys",
                        "grant_resident_key", "resident_role", "resident_key_type", "resident_advclass",
                        "resident_key_amount", "lockdifficulty", "dir", "density", "pass_crawl",
                        "climbable", "togg", "pass_throwing",
                    ):
                        self.by_type[kind][var[1]] = scalar(var[2])

    @lru_cache(maxsize=None)
    def get(self, kind):
        if not kind:
            return {}
        return {**self.get(kind.rpartition("/")[0]), **self.by_type.get(kind, {})}

    def key_ids(self, atom):
        kind = atom["type"]
        if kind.startswith(KEY):
            return {atom.get("lockid")} - {None, ""}
        paths = re.findall(r"/obj/item/roguekey(?:/\w+)*", str(atom.get("keys", "")))
        return {self.get(path).get("lockid") for path in paths} - {None, ""}


def tiles(path):
    if path.suffix == ".jsonl":
        with path.open(encoding="utf-8-sig") as dump:
            for line in dump:
                x, y, z, area, atoms = json.loads(line)
                yield (x, y, z), area, atoms[0], atoms[1:]
        return
    levels, _ = parse_tgm(path)
    for level in levels.values():
        for tile in level:
            turf, area = tile.atoms[-2:]
            objects = [
                {"type": a.path, **{k: scalar(v) for k, v in a.variables.items()}}
                for a in tile.atoms[:-2]
            ]
            yield (tile.x, tile.y, tile.z), area.path, {"type": turf.path}, objects


def offset(point, direction, dz=0):
    x, y, z = point
    dx, dy = STEP[direction]
    return x + dx, y + dy, z + dz


def fits(lock, keys):
    # Mineral doors use the target's masterkey flag. Closets also explicitly
    # accept the singleton in closet/trykeylock even when masterkey is false.
    if not lock.get("locked") or lock.get("door_opened"):
        return True
    if not lock.get("keylock"):
        return False
    return lock.get("lockid") in keys or (
        "lord" in keys and (lock.get("masterkey") or lock["type"].startswith(CHEST))
    )


class City:
    def __init__(self, path, climbs=None):
        self.dynamic = path.suffix == ".jsonl"
        self.defaults = Defaults()
        self.walk = set()
        self.solid = set()
        self.actions = defaultdict(set)
        self.area = {}
        self.doors = {}
        self.boxes = {}
        self.windows = {}
        self.keys = defaultdict(set)
        self.fixtures = []
        self.starts = defaultdict(list)
        self.bridges = set()
        self.gates = set()
        self.closed = set()
        self.bolts = {}
        self.jump_denied = defaultdict(set)
        self.high_furniture = set()
        self.unsafe_ground = set()
        self.controls = {}
        self.levers = {}
        self.secrets = set()
        self.ladders = set()
        self.stairs = {}
        self.denied = defaultdict(set)
        self.crawl_edges = defaultdict(set)
        self.links = defaultdict(list)
        self.water = {}
        self.drops = set()
        self.climbs = {}
        self.covered = set()
        self.air = set()
        self.walls = set()
        self.autofloor = set()
        self.key_hashes = defaultdict(set)
        self.hanging = set()
        self.tile_count = 0
        for p, area, turf, atoms in tiles(path):
            self.tile_count += 1
            kind = turf["type"]
            if kind.startswith(WALL):
                self.walls.add(p)
            if turf.get("density") and kind.startswith("/turf/open/"):
                # Multi-tile fixtures such as the Heart Beast mark adjacent floors dense.
                self.solid.add(p)
            if turf.get("platform"):
                self.covered.add(p)
            if kind.startswith((FLOOR, WATER)):
                self.walk.add(p)
            elif kind == AIR:
                self.air.add(p)
            if kind.startswith(('/turf/open/lava', '/turf/open/chasm')):
                self.unsafe_ground.add(p)
            if kind.startswith(WATER):
                depth = 1 if kind.endswith("/sewer") else 3 if "/deep" in kind or "/river" in kind else 2
                depth = turf.get("water_level") or depth
                self.water[p] = int(depth)
                self.actions[p].add("water" + str(depth))
            for a in atoms:
                self._atom(p, a)
            if p in self.walk or p in self.air or atoms:
                self.area[p] = area
        self._links(climbs)

    def _atom(self, p, a):
        kind = a["type"]
        heading = a.get("dir", 2)
        if (a.get("density") and a.get("climbable") and
                not kind.startswith((STRUCT + "table", STRUCT + "flora/roguetree/stump",
                                     STRUCT + "fluff/railing", WINDOW, "/mob/"))):
            self.high_furniture.add(p)
        if kind.startswith((STRUCT + "chair", STRUCT + "table")):
            self.actions[p].add("aid")
        if kind.startswith("/obj/effect/landmark/start/"):
            self.starts[kind.split("/start/")[1]].append(p)
        if kind.startswith((KEY, RING)):
            self.keys[p].update(self.defaults.key_ids({**self.defaults.get(kind), **a}))
            if kind.startswith(KEY) and a.get("lockid") and a.get("lockhash"):
                self.key_hashes[a["lockid"]].add(a["lockhash"])
        if kind.startswith(FIXTURES):
            a = {**self.defaults.get(kind), **a}
            a.pop("view", None)
            self.fixtures.append((p, a))
        if kind.startswith(DOOR):
            self.doors[p] = a
            side = a.get("dir", 2)
            if not a.get("keylock") and "/deadbolt" in kind and side in STEP:
                self.bolts[p] = offset(p, side)
            self.actions[p].add("lock:" + str(a.get("lockid")) if a.get("locked") else "door")
        elif kind.startswith(CHEST):
            self.boxes[p] = a
            if a.get("density", kind.startswith(CHEST + "/crate")):
                self.solid.add(p)
        elif kind.startswith(WINDOW):
            if kind.startswith(WINDOW + "/openclose") and heading in STEP:
                self.windows[p] = offset(p, heading)
                self.actions[p].add("window")
            else:
                self.solid.add(p)
        elif kind.startswith(GATE):
            x, y, z = p
            width = {p} if self.dynamic else {(x + i, y, z) for i in range(3)}
            self.gates.update(width)
            closed = a["density"] if self.dynamic else not kind.endswith("/preopen")
            if closed:
                self.closed.update(width)
        elif kind.startswith("/obj/gblock"):
            # Gate width handled above, including the raised/lowered simulations.
            return
        elif kind.startswith(LEVER):
            self.levers[p] = a.get("redstone_id")
        elif kind.startswith(WINCH):
            self.controls[p] = a.get("gid")
            if a.get("density", True):
                self.solid.add(p)
        elif kind.startswith(HATCH):
            if kind.startswith(HATCH + "/gatehatch"):
                self.bridges.add(p)
                self.actions[p].add("bridge")
            if not self.dynamic and not a.get("togg"):
                self.covered.add(p)
        elif kind.startswith(BARS):
            if kind.startswith((BARS + "/grille", BARS + "/pipe")):
                if not self.dynamic and not a.get("togg"):
                    self.covered.add(p)
            elif a.get("density", True):
                self.solid.add(p)
        elif kind.startswith(STRUCT + "plasticflaps"):
            self.actions[p].add("crawl")
        elif kind.startswith(STRUCT + "ladder"):
            self.ladders.add(p)
            if not self.dynamic:
                self.covered.add(p)  # /ladder has BLOCK_Z_OUT_DOWN.
        elif kind.startswith(STRUCT + "stairs") and heading in STEP:
            self.stairs[p] = heading
        elif has_seat_back(kind):
            # Avoid crossing the back of a chair or church pew in either
            # direction even when empty. The aisle along the seat stays open.
            if a.get("density"):
                self.solid.add(p)
            if heading in STEP:
                q = offset(p, {1: 2, 2: 1, 4: 8, 8: 4}[heading])
                self.denied[p].add(q)
                self.denied[q].add(p)
        elif kind.startswith(STRUCT + "fluff/statue"):
            # CanPass and on_exit block the facing edge even at density=0.
            statue = {**self.defaults.get(kind), **a}
            if statue.get("density"):
                self.solid.add(p)
            facing = statue.get("dir", 2)
            if facing in STEP:
                q = offset(p, facing)
                self.denied[p].add(q)
                self.denied[q].add(p)
                self.jump_denied[p].add(q)
                self.jump_denied[q].add(p)
        elif kind.startswith(STRUCT + "fluff/railing"):
            rail = {**self.defaults.get(kind), **a}
            heading = rail.get("dir", 2)
            if heading in STEP and rail.get("pass_crawl"):
                q = offset(p, heading)
                self.crawl_edges[p].add(q)
                self.crawl_edges[q].add(p)
            elif heading in STEP:
                q = offset(p, heading)
                self.denied[p].add(q)
                self.denied[q].add(p)
                if kind.startswith(STRUCT + "fluff/railing/fence"):
                    self.jump_denied[q].add(p)
                if not rail.get("pass_throwing", True):
                    self.jump_denied[p].add(q)
        elif kind.startswith(STRUCT + "secret_wall_controller"):
            self.actions[p].add("secret")
            self.secrets.add(p)
        elif a.get("density", kind.startswith(STATIC_SOLID + STATIC_CLIMB)) and not kind.startswith("/mob/"):
            if a.get("climbable", kind.startswith(STATIC_CLIMB)):
                self.actions[p].add("furniture")
            else:
                self.solid.add(p)

    def _links(self, climbs):
        if not self.dynamic:
            self.autofloor = {(x, y, z+1) for x, y, z in self.walls} & self.air
            self.walk.update(self.autofloor)
        self.walk.update(self.covered & self.air)
        self.walk.update(self.secrets)
        self.walk.difference_update(self.solid)
        for p in self.ladders:
            x, y, z = p
            for q in ((x, y, z+1), (x, y, z-1)):
                if q in self.ladders:
                    self.links[p].append((q, 0, "ladder"))
        for p, heading in self.stairs.items():
            q = offset(p, heading, 1)
            if self.stairs.get(q) == heading:
                self.links[p].append((q, 0, "stairs"))
                self.links[q].append((p, 0, "stairs"))
                self.jump_denied[p].add(offset(p, heading))
                self.jump_denied[q].add(offset(q, {1: 2, 2: 1, 4: 8, 8: 4}[heading]))
                self.denied[p].add(offset(p, heading))
                self.denied[q].add(offset(q, {1: 2, 2: 1, 4: 8, 8: 4}[heading]))
        if climbs:
            with climbs.open(encoding="utf-8-sig") as f:
                for row in csv.DictReader(f):
                    p = tuple(int(row[c+"1"]) for c in "xyz")
                    q = tuple(int(row[c+"2"]) for c in "xyz")
                    skill = int(row["skill"])
                    if p in self.solid or q in self.solid:
                        continue
                    if p in self.air and p not in self.walk:
                        self.hanging.add(p)
                    if q in self.air and q not in self.walk:
                        self.hanging.add(q)
                    self.links[p].append((q, skill, row["action"]))
                    edge = (skill, row["action"])
                    self.climbs[p, q] = min(self.climbs.get((p, q), edge), edge)
        self.graph = self.walk | self.hanging
        self.adjacent = {}
        for p in self.walk:
            x, y, z = p
            possible = ((x+1, y, z), (x-1, y, z), (x, y+1, z), (x, y-1, z))
            self.adjacent[p] = tuple(q for q in possible if q in self.walk and q not in self.denied.get(p, ()))

    def search(self, start, keys=(), *, gates=None, bridge=True, skill=0, water=3,
               windows=True, furniture=True, allowed_z=None, reverse=False, exclude=(),
               released=(), secrets=False, team=False, climbing=True, jumps=0,
               jump_from_hang=False, crawling=True):
        """Cardinal BFS. Invert all directed edges for independent return tests."""
        blocked = {p for p, lock in self.doors.items() if not fits(lock, keys) and p not in self.bolts}
        blocked.difference_update(released)
        blocked.update(exclude)
        if not secrets:
            blocked.update(self.secrets)
        if gates is None:
            blocked.update(self.closed)
        elif not gates:
            blocked.update(self.gates)
        if not bridge:
            blocked.update(self.bridges)
        if water < 3:
            blocked.update(p for p, depth in self.water.items() if depth > water)
        if not furniture:
            blocked.update(p for p, actions in self.actions.items() if "furniture" in actions)
        if not crawling:
            blocked.update(p for p, actions in self.actions.items() if "crawl" in actions)
        if not windows:
            blocked.update(self.windows)
        if start not in self.walk or start in blocked:
            return {}
        if reverse:
            adj, links = self.reversed_edges()
        else:
            adj, links = self.adjacent, self.links
        airborne = self.jump_edges(jumps, bridge, reverse, jump_from_hang) if jumps else {}
        prev = {start: None}
        queue = deque([start])
        while queue:
            p = queue.popleft()
            targets = adj.get(p, ())
            if not crawling and p in self.crawl_edges:
                targets = tuple(q for q in targets if q not in self.crawl_edges[p])
            if p in links:
                targets += tuple(q for q, req, action in links[p] if q in self.graph and (
                    action in ("stairs", "ladder") or climbing and (
                        req <= skill or team and action.startswith(("hang", "vault"))
                        and req == skill+1 and "aid" not in self.actions.get(q if reverse else p, ())
                    )
                ))
            if p in airborne:
                targets += tuple(airborne[p])
            for q in targets:
                if q in prev or q in blocked or allowed_z is not None and q[2] not in allowed_z:
                    continue
                src, dst = (q, p) if reverse else (p, q)
                if dst in self.bolts and dst not in released and self.doors[dst].get("locked") and src != self.bolts[dst]:
                    continue
                if dst in self.windows and src != self.windows[dst]:
                    continue
                prev[q] = p
                queue.append(q)
        return prev

    @lru_cache(maxsize=4)
    def jump_edges(self, distance=2, bridge=True, reverse=False, from_hangs=False):
        """Sparse non-destructive jump edges, separately reversible."""
        from jump_routes import jumps

        if not reverse:
            return jumps(self, distance, bridge, from_hangs)
        back = defaultdict(dict)
        for start, routes in self.jump_edges(distance, bridge, from_hangs=from_hangs).items():
            for end, through in routes.items():
                back[end][start] = through
        return back

    @lru_cache(maxsize=1)
    def reversed_edges(self):
        adj = defaultdict(list)
        links = defaultdict(list)
        for p, neighbors in self.adjacent.items():
            for q in neighbors:
                adj[q].append(p)
        for p, edges in self.links.items():
            for q, skill, action in edges:
                links[q].append((p, skill, action))
        return {p: tuple(qs) for p, qs in adj.items()}, links

    def approach(self, p, seen):
        """Check contact on the same tile or from one of the eight neighbours.

        A diagonal needs at least one unobstructed cardinal side. Contact is
        conservative when an object shares a tile with bars or a window.
        """
        x, y, z = p
        near = [offset(p, d) for d in STEP]
        for q in (p, *near):
            if q in seen and q in self.walk:
                return q
        for dx in (-1, 1):
            for dy in (-1, 1):
                q = (x+dx, y+dy, z)
                if q in seen and q in self.walk and ((x+dx, y, z) in seen or (x, y+dy, z) in seen):
                    return q
        return None

    def collect(self, start, initial=(), *, one_way=False, **options):
        """Recompute reach after each set of newly acquired keys.

        Only the intersection of outbound and return searches can accumulate
        keys and bring them back to the origin for the next round. The
        optional one_way mode is an upper bound merging all branches.
        """
        keys = set(initial)
        taken = {}
        iteration = 0
        while True:
            out = self.search(start, keys, **options)
            back = out if one_way else self.search(start, keys, reverse=True, **options)
            seen = out.keys() & back.keys() & self.walk
            found = set()
            for p, ids in self.keys.items():
                if p in taken or not fits(self.boxes.get(p, {}), keys):
                    continue
                q = self.approach(p, seen)
                if q:
                    taken[p] = (iteration, q, path(out, q), path(back, q))
                    found.update(ids)
            if found <= keys:
                return keys, taken, out, back
            keys.update(found)
            iteration += 1


def path(previous, end):
    result = []
    if end not in previous:
        return result
    while end is not None:
        result.append(end)
        end = previous[end]
    return list(reversed(result))
