#!/usr/bin/env python3
"""Check Hamlet locks, key placement, and directed paths, optionally on a BYOND survey."""

import argparse
from pathlib import Path

from access_graph import BARS, CHEST, City, DOOR, KEY, LOCKED, RING, STEP, fits, offset, path
from audit_fixtures import BANK_SITES
from audit_smallforest import AuditFailure, require


CITY = Path("_maps/map_files/roguetown/otherz/roguehamlet.dmm")
MARKET = (67, 56, 2)
DRAIN = (62, 120, 1)
BOLT = (71, 155, 2)
ESCORT_HALL = (54, 154, 1)
ESCORT_GATE = (54, 155, 1)
SALT_PASSAGES = ((54, 156, 1), (61, 157, 1))
GUARD = {"garrison", "walls", "armory", "dungeon", "manor"}
FREE_KEYS = {"house1", "monastery", "spooky_village"}


def locks(city):
    ids = {values["lockid"] for kind, values in city.defaults.by_type.items()
           if kind.startswith(KEY) and values.get("lockid")}
    ids.update(k for keys in city.keys.values() for k in keys)
    for p, lock in city.doors.items():
        if lock.get("grant_resident_key") and lock.get("resident_role") and lock.get("resident_key_type"):
            ids.add(lock["lockid"])
    for p, lock in city.fixtures:
        if not lock["type"].startswith(LOCKED):
            continue
        kind = lock.get("lockid")
        if not kind:
            if lock["type"].startswith(CHEST + "/dirthole"):
                continue  # Closed graves are dug open instead of unlocked.
            require(not lock.get("locked") or p in city.bolts, f"Orphaned lock at {p}")
            continue
        require(lock.get("keylock"), f"Missing keylock for {kind} at {p}")
        require(kind in ids, f"No key source for {kind} at {p}")
        if city.dynamic:
            value = lock.get("lockhash")
            require(value and value in city.key_hashes.get(kind, {value}), f"Key mismatch at {p}")
            city.key_hashes[kind].add(value)
    for p, key in {
        (89, 77, 2): "warden", (90, 77, 2): "warden", (86, 73, 3): "warden",
        (104, 105, 1): "spooky_village",
        (17, 124, 1): "hamlet_burrow", (112, 117, 2): "spooky_village", (104, 119, 2): "spooky_village",
        (55, 56, 2): "butcher", (58, 53, 2): "butcher",
        (50, 67, 2): "farm", (57, 62, 2): "farm", (75, 92, 1): "nightmaiden",
        (84, 61, 2): "garrison", (51, 138, 2): "steward", (58, 99, 2): "shop",
        (63, 85, 1): "walls", (67, 83, 1): "walls", (68, 84, 1): "walls", (94, 107, 1): "walls",
        (57, 117, 2): "walls", (90, 114, 2): "walls", (68, 115, 1): "physician",
        (56, 108, 1): "garrison", ESCORT_GATE: "dungeon",
        (51, 94, 1): "crafterguild", (49, 94, 2): "crafterguild",
        (66, 144, 1): "vault", (66, 147, 1): "vault",
        (61, 84, 4): "walls", (71, 84, 4): "walls", (54, 126, 3): "walls",
        (59, 93, 2): "shop", (56, 97, 2): "shop", (61, 98, 2): "shop", (86, 115, 3): "keeper2",
        (77, 120, 1): "physician", (89, 126, 2): "church", (84, 124, 2): "church", (81, 124, 2): "church",
        (77, 124, 2): "church", (82, 122, 2): "inquisition",
        (75, 145, 3): "manor", (78, 147, 3): "guestroom1", (78, 143, 3): "guestroom2",
    }.items():
        door = city.doors.get(p, {})
        require(door.get("lockid") == key and door.get("locked"), f"Expected locked {key} door at {p}")
    gate = city.doors[ESCORT_GATE]
    require(gate["type"] == DOOR + "/bars" and gate.get("density") and not gate.get("door_opened"),
            f"Expected a closed iron gate at {ESCORT_GATE}")
    require((56, 107, 1) not in city.doors, "Stacked locked doors at the garrison landing")
    for p, key in {(72, 41, 2): "house2", (44, 52, 2): "house4"}.items():
        door = city.doors.get(p, {})
        require(door.get("grant_resident_key") and door.get("lockid") == key, f"Lost resident claim at {p}")
    for p, key in {
        (87, 114, 3): "keeper2",
        (74, 42, 3): "house2", (47, 53, 2): "house4", (90, 58, 3): "walls", (61, 117, 2): "walls",
    }.items():
        require(city.boxes.get(p, {}).get("lockid") == key, f"Wrong chest lock at {p}")
    tithe = city.boxes.get((119, 179, 4), {})
    require(tithe.get("locked") and tithe.get("lockid") == "monastery"
            and "monastery" in city.keys.get((115, 180, 4), ()), "Check monastery key and iron chest")
    for y, room in ((146, "guestroom1"), (144, "guestroom2")):
        box = city.boxes.get((79, y, 3), {})
        require(box.get("locked") and box.get("lockid") == room, f"Check private chest for {room}")
        require([p for p, ids in city.keys.items() if room in ids] == [(77, 142, 3)],
                f"Expected both copies of {room} in the guest key chest")
    for p, (lock_id, contents) in {
        (77, 142, 3): ("servant", {"guestroom1", "guestroom2"}),
        (60, 77, 2): ("shop", {"stall1"}), (72, 73, 2): ("shop", {"stall2"}),
        (61, 67, 2): ("shop", {"stall3"}), (72, 71, 2): ("shop", {"stall4"}),
        (51, 147, 1): ("garrison", {"dungeon", "walls", "armory"}),
        (52, 136, 2): ("steward", {"butcher"}),
        (53, 136, 3): ("steward", {"vault", "hand", "tower"}),
        (53, 137, 3): ("steward", {"steward", "shop", "dungeon"}),
        (80, 93, 2): ("innkeep", {"tavern", "innkeep"}),
        (67, 160, 2): ("royal", {"lord"}),
    }.items():
        box = city.boxes.get(p, {})
        require(box.get("locked") and box.get("lockid") == lock_id and contents <= city.keys[p],
                f"Check {lock_id} key storage at {p}")
    for p in ((63, 87, 3), (69, 87, 3), (60, 85, 4), (72, 85, 4), (53, 137, 2)):
        require(any(q == p and a["type"] == BARS and a.get("density") for q, a in city.fixtures),
                f"Missing jump barrier at {p}")
    require([p for p, keys in city.keys.items() if "lord" in keys] == [(67, 160, 2)],
            "Missing or duplicate master key site")
    bars = {p for p, a in city.fixtures if a["type"] == BARS and a.get("density")}
    for x, y in ((45, 107), (50, 107), (46, 111), (50, 111), (53, 111), (53, 114), (94, 106)):
        require((x, y, 1) in bars, f"Missing upright bars at {(x, y, 1)}")


def merchant_route(city):
    # The left seat is in the only straight aisle to the upstairs landing.
    west, seat = (58, 100, 3), (59, 100, 3)
    require(seat in city.adjacent[west] and west in city.adjacent[seat],
            "A seat back obstructs the merchant landing")
    start, counter = (59, 103, 3), (57, 101, 2)
    keys = city.keys[(59, 102, 3)]
    require({"merchant", "shop"} <= keys, "Missing desk keyring")
    for reverse in (True, False):
        seen = city.search(start, keys, reverse=reverse, water=0, climbing=False,
                           crawling=False, windows=False, furniture=False)
        require(counter in seen, "No walking route between the merchant desk and the counter")


def bank_routes(city):
    """Check the operator tile from each actual job landmark with its own keys."""
    for role, ring, machine in (
        ("merchant", "merchant", "vaultbank/merchant"),
        ("barkeeper", "innkeep", "vaultbank/innkeeper"),
        ("nightman", "nightman", "vaultbank/bathhouse"),
        ("priest", "priest", "vaultbank/church"),
        ("steward", "steward", "steward"),
    ):
        kind = RING + "/" + ring
        keys = city.defaults.key_ids({"type": kind, **city.defaults.get(kind)})
        require(keys and city.starts[role], f"Missing keys or starts for {role}")
        front = offset(BANK_SITES[machine], 2)
        for start in city.starts[role]:
            for reverse in (False, True):
                seen = city.search(start, keys, reverse=reverse, water=0, climbing=False,
                                   furniture=False, windows=False, crawling=False)
                require(front in seen, f"No {role} route between {start} and {front}, reverse={reverse}")
                if role != "steward":
                    continue
                vault = offset(BANK_SITES["vaultbank"], 2)
                chest = (53, 136, 3)
                require(vault not in seen, "Steward can walk to the crown bank without collecting the vault key")
                require(offset(chest, 4) in seen and chest in city.boxes and fits(city.boxes[chest], keys)
                        and city.boxes[chest].get("locked") and "vault" in city.keys[chest],
                        f"Check locked vault key chest at {chest}")
                with_key = city.search(offset(chest, 4), keys | {"vault"}, reverse=reverse, water=0,
                                       climbing=False, furniture=False, windows=False, crawling=False)
                require(vault in with_key, f"No route from the key chest to the crown bank, reverse={reverse}")


def routes(city):
    bank_routes(city)
    merchant_route(city)
    # The upper bound merges even non-returning paths. A key on an
    # unreachable return branch must not unlock an unguarded winch either.
    targets = {(60, 84, 1), (72, 84, 1), (55, 109, 1), (50, 109, 1), (53, 116, 1),
               (66, 150, 1), (67, 160, 2), (70, 133, 2), (52, 140, 2), (52, 140, 3), *city.controls}
    for gates, bridge in ((True, True), (False, False)):
        keys, _, reached, _ = city.collect(MARKET, one_way=True, gates=gates, bridge=bridge)
        require(not keys - FREE_KEYS, f"Public service keys: {sorted(keys - FREE_KEYS)}")
        for p in targets:
            require(not city.approach(p, reached), f"Unguarded approach at {p}, gates={gates}")
    for p, q in (((70, 114, 1), (71, 114, 2)), ((76, 114, 1), (75, 114, 2))):
        require((q, 0, "stairs") in city.links[p] and (p, 0, "stairs") in city.links[q],
                f"Broken stairs between {p} and {q}")
    for p, q in (
        ((72, 41, 2), (71, 41, 2)), ((72, 41, 2), (73, 41, 2)),
        ((44, 52, 2), (44, 51, 2)), ((44, 52, 2), (44, 53, 2)),
        ((61, 84, 4), (62, 84, 4)), ((71, 84, 4), (70, 84, 4)),
        (ESCORT_GATE, ESCORT_HALL), (ESCORT_GATE, SALT_PASSAGES[0]),
    ):
        require(q in city.adjacent.get(p, ()) and p in city.adjacent.get(q, ()),
                f"Unusable threshold between {p} and {q}")
    for reverse in (False, True):
        wading = city.search(MARKET, water=1, windows=False, furniture=False,
                             reverse=reverse, climbing=False)
        require(DRAIN in wading, f"Missing shallow culvert route (reverse={reverse})")
    sewer = city.search(DRAIN, allowed_z={1})
    for p in ((67, 84, 1), (45, 120, 1), (93, 107, 1), (70, 126, 1)):
        require(p in sewer, f"Disconnected sewer at {p}")
    for p in ((60, 84, 1), (72, 84, 1), (55, 109, 1), (46, 94, 1), (67, 115, 1),
              (48, 92, 1), (67, 116, 1), (67, 117, 1)):
        require(not city.approach(p, sewer), f"Free access from sewer to {p}")

    # A character standing at the old loose key location must still be
    # able to retrieve it and return, without already owning a key.
    for start, target, key in (
        ((46, 94, 1), (48, 92, 1), "craftermaster"),
        ((67, 115, 1), (67, 117, 1), "physician"),
        ((47, 94, 2), (45, 93, 2), "crafterguild"),
        ((50, 102, 2), (49, 102, 2), "tailor"),
        ((55, 53, 2), (55, 52, 2), "butcher"),
        ((72, 48, 2), (70, 47, 2), "house1"),
        ((77, 60, 3), (75, 61, 3), "garrison"),
    ):
        require(key in city.keys.get(target, ()) and not city.boxes.get(target, {}).get("locked"),
                f"Missing or locked {key} supply at {target}")
        outward, back = (city.search(start, reverse=reverse, water=0, climbing=False, windows=False,
                                     furniture=False) for reverse in (False, True))
        require(city.approach(target, outward.keys() & back.keys()), f"Unreachable {key} supply at {target}")

    # Keyless court roles can unbolt the west-facing latch without opening
    # the adjoining manor door. They can come back through the released bolt.
    require(city.bolts.get(BOLT) == (70, 155, 2), "Audience door bolt faces the wrong side")
    ordinary = dict(climbing=False, water=0, windows=False)
    leave = city.search(MARKET, reverse=True, **ordinary)
    enter = city.search(MARKET, released={BOLT}, **ordinary)
    require(len(city.starts["courtagent"]) == 2 and all(p in leave and p in enter for p in city.starts["courtagent"]),
            "No return path via audience door for Court Agent")
    for role, ring in (("monk", "churchie"), ("templar", "churchie"), ("wapprentice", "mageapprentice")):
        kind = RING + "/" + ring
        keys = city.defaults.key_ids({"type": kind, **city.defaults.get(kind)})
        for reverse in (False, True):
            seen = city.search(MARKET, keys, reverse=reverse, furniture=False, **ordinary)
            require(city.starts[role] and all(p in seen for p in city.starts[role]),
                    f"Check {role} route with {ring} keys (reverse={reverse})")
    # Reaching the jailer is already an escape, even if the outer jail stays locked.
    cells = city.starts["prisonerr"]
    captives = {p for role in ("prisonerr", "prisonerb", "hostage") for p in city.starts[role]}
    require(len(cells) == 2 and len(captives) == 6, "Expected six distinct captive starts")
    for start in cells:
        inside = city.search(start)
        for role in ("prisonerr", "prisonerb", "hostage"):
            require(len(set(city.starts[role]) & inside.keys()) == 1, f"Check {role} in cell at {start}")
    for p in captives:
        escaped = city.search(p)
        require(MARKET not in escaped and ESCORT_HALL not in escaped, f"Unsecured cell at {p}")
        for q, ids in city.keys.items():
            require(not (ids & GUARD and city.approach(q, escaped)), f"Prisoner in reach of keys at {q}")
    # A guard escorting a prisoner needs a dry walking route entirely on the cell level.
    escort = (59, 153, 1)
    require(escort in city.starts["dungeoneer"], f"Missing dungeoneer start at {escort}")
    for reverse in (False, True):
        seen = city.search(escort, {"dungeon"}, reverse=reverse, allowed_z={1}, furniture=False, **ordinary)
        for p in (*SALT_PASSAGES, *captives):
            require(p in seen, f"No escort path to {p} with dungeon key (reverse={reverse})")
    require(SALT_PASSAGES[0] not in city.search(ESCORT_HALL), f"Keyless route past {ESCORT_GATE}")
    # Dense winches must be operated from the walkway immediately south.
    for p, gate in (((66, 86, 3), "townin"), ((66, 134, 3), "lord")):
        require(city.controls.get(p) == gate and p in city.solid and p not in city.denied[offset(p, 2)],
                f"Check winch and operator access at {p}")
    for keys, goals in (
        ({"nightmaiden"}, [(73, 92, 1), *city.starts["nightmaiden"]]),
        ({"church"}, [(83, 123, 2), (83, 123, 1)]),
        (GUARD, [*SALT_PASSAGES, (55, 109, 1), *city.starts["dungeoneer"], *city.starts["prisonerr"]]),
        ({"walls"}, [(60, 84, 1), (72, 84, 1), (66, 85, 3), (66, 133, 3)]),
        ({"physician"}, [(79, 120, 1), (67, 115, 1), *city.starts["apothecary"]]),
        ({"church", "graveyard", "keeper"}, [(73, 125, 2), *city.starts["druid"]]),
        ({"keeper", "keeper2", "church", "graveyard"}, [(87, 115, 3), (88, 116, 3), *city.starts["keeper"]]),
        ({"crafterguild"}, [(46, 94, 1), *city.starts["guildsman"], *city.starts["sapprentice"]]),
        ({"steward", "garrison", "manor", "servant"}, [(54, 136, 3)]),
    ):
        for reverse in (False, True):
            seen = city.search(MARKET, keys, reverse=reverse, **ordinary)
            missing = set(goals) - seen.keys()
            require(not missing, f"No {'return' if reverse else 'entry'} path for {sorted(keys)} at {missing}")


def watch_yard(city):
    """Wardens can use either gate leaf and the stores with their actual starting rings."""
    yard = (89, 78, 2)
    stores = ((85, 82, 2), (88, 70, 3), (89, 82, 3))
    walk = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False)
    for role, ring in (("warden", "guard"), ("bogmaster", "wardenmaster")):
        kind = RING + "/" + ring
        keys = city.defaults.key_ids({"type": kind, **city.defaults.get(kind)})
        require("warden" in keys and city.starts[role], f"Missing watch key or start for {role}")
        for reverse in (False, True):
            seen = city.search(yard, keys, reverse=reverse, **walk)
            require(all(p in seen for p in city.starts[role]), f"Watch cut off from yard: {role}")
            require((90, 75, 2) in seen and MARKET in seen, f"No patrol route for {role}")
            for p in stores:
                lock = city.boxes.get(p, {})
                require(lock.get("locked") and lock.get("lockid") == "warden"
                        and fits(lock, keys) and city.approach(p, seen), f"Check watch stores at {p}")
    for x in (89, 90):
        p = x, 77, 2
        for y in (76, 78):
            q = x, y, 2
            require(q in city.adjacent[p] and p in city.adjacent[q], f"Blocked watch gate at {p}")
    require(yard not in city.search(MARKET, **walk), "Public entrance to watch yard")


def west_road(city):
    walk = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False)
    # Visitors can walk to the forest without triggering a camp transition.
    for reverse in (False, True):
        road = city.search((6, 137, 2), reverse=reverse, allowed_z={2}, **walk)
        require(all((1, y, 2) in road for y in range(135, 138)), "Blocked west forest road")


def forest_watch(city, forest):
    """Check both sides of the old post with and without the town watch key."""
    gate = (120, 46, 2)
    lock = forest.doors.get(gate, {})
    require(lock.get("lockid") == "warden" and lock.get("locked") and lock.get("keylock")
            and lock.get("lockhash") and lock["lockhash"] == city.doors[89, 77, 2].get("lockhash"),
            "The abandoned post must use the town watch key")
    camps = {(x, 128, 2) for x in range(110, 114)} | {(64, 124, 2), (76, 125, 2), (86, 122, 2)}
    walk = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False, allowed_z={2})
    for reverse in (False, True):
        # A player arriving at one pad must be able to leave without
        # crossing a second pad and starting another travel action.
        road = forest.search((127, 43, 2), reverse=reverse, exclude=camps, **walk)
        require(gate not in road and (120, 43, 2) in road and (121, 47, 2) in road,
                "Check the public footpath and access to the watch ledger")
        edges = forest.adjacent if reverse else forest.reversed_edges()[0]
        for p in camps:
            require(p in forest.walk and any(q in road for q in edges.get(p, ())),
                    f"Isolated forest camp link at {p}")
        start, end = (119, 46, 2), (121, 46, 2)
        direct = forest.search(start, {"warden"}, reverse=reverse, **walk)
        public = forest.search(start, reverse=reverse, **walk)
        require(path(direct, end) == [start, gate, end], "Watch gate is not passable with the key")
        require(len(path(public, end)) > 3, "Missing public bypass or open watch gate")
    print(f"  grove_camp_landings={len(camps)} watch_gate=2 bypass={len(path(public, end)) - 1}")


def cave_stores(city):
    """Check each side of the lever grille separately, then the keyed storeroom."""
    walk = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False, allowed_z={1})
    key, prize = (11, 120, 1), (16, 128, 1)
    require("hamlet_burrow" in city.keys.get(key, ()) and key in city.boxes
            and not city.boxes[key].get("locked"), "Missing accessible forge key")
    for reverse in (False, True):
        start = city.search((6, 111, 1), reverse=reverse, **walk)
        require((8, 110, 1) in start and (8, 109, 1) in start, "Cannot reach west cave lever")
        inner = (10, 109, 1)
        before = city.search(inner, reverse=reverse, **walk)
        require((10, 110, 1) in before and city.approach(key, before), "Cave key or return lever blocked")
        require(not city.approach(prize, before), "Forge store bypass")
        after = city.search(inner, {"hamlet_burrow"}, reverse=reverse, **walk)
        require(city.approach(prize, after), "No return path through the forge store")
        coast = city.search((112, 34, 1), reverse=reverse, **{**walk, "water": 3})
        require(city.approach((88, 41, 1), coast), "Coastal cache unreachable")
        ladder = (121, 135, 1)
        hive = city.search(ladder, reverse=reverse, **walk)
        require(city.approach((120, 175, 1), hive), "No dry path between spider cache and ladder")
        # Follow the flooded route through the eastern ruins. No climbing or digging.
        wet = {**walk, "water": 3, "reverse": reverse}
        ruins = city.search(ladder, **wet)
        require(city.approach((117, 120, 1), ruins), "Chair obstructs the crypt store")
        require(not city.approach((103, 107, 1), ruins), "Crypt store bypass")
        unlocked = city.search(ladder, {"spooky_village"}, **wet)
        require(city.approach((103, 107, 1), unlocked), "Village key does not give access to crypt store")


def village_stores(city):
    """Check normal walking access in the eastern ruins, with and without the local key."""
    road = (111, 134, 2)
    open_stores = {(112, 132, 2), (117, 119, 2), (99, 112, 2)}
    locked_stores = {(111, 119, 2), (105, 120, 2), (111, 110, 2), (112, 104, 2), (101, 102, 2)}
    walk = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False, allowed_z={2})
    require("spooky_village" in city.keys.get((111, 131, 2), ()), "Missing village key")
    for keys in (set(), {"spooky_village"}):
        outward = city.search(road, keys, **walk)
        back = city.search(road, keys, reverse=True, **walk)
        both = outward.keys() & back.keys()
        require(city.approach((111, 131, 2), both), "Village key shelf inaccessible")
        for p in open_stores | locked_stores:
            require(p in city.boxes, f"Missing village store at {p}")
            if not keys and p in locked_stores:
                require(not city.approach(p, outward), f"Unlocked village route to {p}")
            else:
                require(city.approach(p, both), f"Blocked village store at {p}")


def garrison_routes(city):
    """Both stores must be reachable on foot with the starting ring, even from the court."""
    stock = {(43, y, 2) for y in range(114, 118)} | {(44, 117, 2)}
    stock.update((x, 135, 1) for x in (54, 55, 56, 58, 59, 60))
    stock.update((x, y, 1) for x in (58, 60) for y in (137, 138))
    outside = city.search(MARKET, FREE_KEYS, jumps=2, skill=2, jump_from_hang=True)
    for p in stock:
        require(not city.approach(p, outside), f"Public access to garrison stores at {p}")
    walking = dict(water=0, climbing=False, windows=False, crawling=False, furniture=False)
    for role, ring, count in (("guardsman", "guardcastle", 4), ("manorguardsman", "guardcastle", 4),
                              ("knight", "guardknight", 2), ("squire", "squire", 2)):
        kind = RING + "/" + ring
        keys = city.defaults.key_ids({"type": kind, **city.defaults.get(kind)})
        require(keys and len(city.starts[role]) == count, f"Check starts and ring for {role}")
        for start in city.starts[role]:
            forward = city.search(start, keys, **walking)
            back = city.search(start, keys, reverse=True, **walking)
            both = forward.keys() & back.keys()
            for p in stock:
                require(city.approach(p, both), f"No round trip from {role} at {start} to {p}")


def farm_routes(city):
    """Check dry, two-way walks for each Soilson using only the starting keyring."""
    keys = {"farm", "stable1", "stable2"}
    stops = {
        "seeds": (53, 66, 2), "bucket": (49, 64, 2), "well": (45, 64, 2),
        "compost": (47, 70, 2), "second composter": (47, 71, 2),
        "wheat plot": (48, 70, 2), "water": (54, 68, 2), "millstone": (55, 63, 2),
        "worktable": (56, 63, 2), "oven": (55, 66, 2), "inn": (73, 101, 2),
        "shop entrance": (59, 92, 2), "second wheat plot": (49, 70, 2),
        "farm cart": (57, 68, 2), "stockpile": (56, 92, 2),
        "bank": (61, 91, 2), "seed store": (60, 105, 2),
    }
    starts = set(city.starts["farmer"])
    require(len(starts) == 4, f"Check farmer starts: {starts}")
    options = dict(water=0, climbing=False, windows=False, furniture=False, crawling=False)
    # The stone hedge at the end of the water path has density=0 but blocks
    # standing movement. A shopper must be able to use the gate both ways.
    inside, outside = (58, 69, 2), (59, 69, 2)
    for start, end in ((inside, outside), (outside, inside)):
        walk = city.search(start, keys, **options)
        require(end in walk and walk[end] != start and (59, 72, 2) in walk,
                f"Check farm hedge and gate from {start}")
    # The cook can walk along the bridge, but not through the statue's south edge.
    statue, bridge = (68, 90, 2), (68, 89, 2)
    require(bridge in city.denied[statue] and statue in city.denied[bridge]
            and (67, 89, 2) in city.adjacent[bridge], "Check the market bridge statue")
    # Staff unlock only the street and lobby doors. Never give the customer a shop key.
    public = {(59, 93, 2), (56, 97, 2)}
    counter, staff = (57, 99, 2), (57, 101, 2)
    for start in sorted(starts):
        out = city.search(start, keys, **options)
        back = city.search(start, keys, reverse=True, **options)
        for label, p in stops.items():
            near = [p] if label in ("inn", "shop entrance") else [p, *(offset(p, d) for d in STEP)]
            require(fits(city.boxes.get(p, {}), keys), f"Locked farm supply at {p}")
            require(any(q in out and q in back and p not in city.denied.get(q, ())
                        and p not in city.crawl_edges.get(q, ()) for q in near),
                    f"No round trip from {start} to {label} at {p}")
        require(counter not in out, f"Closed shop reachable from {start}")
        for reverse in (False, True):
            trading = city.search(start, keys, reverse=reverse, released=public, **options)
            require(counter in trading, f"Open shop route blocked for {start}, reverse={reverse}")
            require(staff not in trading, f"Shop staff route accessible for {start}, reverse={reverse}")
    print(f"  farm_starts={len(starts)} farm_round_trips={len(starts) * (len(stops) + 1)}")


def jump_checks(city):
    """Include takeoff, transit and landing. A border is not an upright grille."""
    targets = {(60, 84, 1), (72, 84, 1), (55, 109, 1), (50, 109, 1), (53, 116, 1),
               (66, 150, 1), (67, 160, 2), (70, 133, 2), (52, 140, 2), (52, 140, 3),
               (54, 123, 2), (57, 98, 2), (88, 116, 3), (87, 124, 2), (79, 120, 1), *city.controls}
    # All gates open is the upper bound for barrier removal. A raised
    # bridge can also change the available airborne paths and landings.
    for bridge in (True, False):
        hall = city.search(ESCORT_HALL, gates=True, bridge=bridge, jumps=2, skill=3)
        require(SALT_PASSAGES[0] not in hall, f"Jump past {ESCORT_GATE}, bridge={bridge}")
        seen = city.search(MARKET, FREE_KEYS, gates=True, bridge=bridge, jumps=2, skill=3)
        for p in targets:
            require(not city.approach(p, seen), f"Jump bypass at {p}, bridge={bridge}")
        for p, ids in city.keys.items():
            lock = city.boxes.get(p, {})
            if ids - FREE_KEYS and not lock.get("locked"):
                require(not city.approach(p, seen), f"Jump to spare keys at {p}")
    # Two service rooms used to have a second, keyless way in.
    public = city.search(MARKET, water=0, jumps=2)
    for room in ((50, 66, 2), (73, 92, 1)):
        require(room not in public, f"Keyless service entrance at {room}")
    # Approach the closed outer gate from the market bridge. The basic
    # jump must not replace the wet detour. Keep a skilled roof crossing.
    bridgehead, lane, yard = (66, 81, 2), (66, 89, 2), (66, 137, 2)
    closed = dict(gates=False, jumps=2, skill=2, jump_from_hang=True)
    require(lane not in city.search(bridgehead, water=0, **closed),
            "Dry shortcut through the closed market gate below climb rank 3")
    detour = city.search(bridgehead, water=1, **closed)
    require(lane in detour and yard not in detour,
            "Check the shallow route around the gate and the inner gate lock")
    expert = city.search(bridgehead, gates=False, jumps=2, skill=3, water=0)
    require(lane in expert, "Missing dry climb over the outer gate")
    require(yard not in city.search(lane, **closed),
            "Unskilled shortcut into the inner courtyard")
    # jump_action does not itself reject a mob hanging in open space.
    # This is deliberately the stricter, higher-risk bypass model.
    hall = city.search(ESCORT_HALL, gates=True, jumps=2, skill=2, jump_from_hang=True)
    require(SALT_PASSAGES[0] not in hall, f"Jump from a hang past {ESCORT_GATE}")
    seen = city.search(MARKET, FREE_KEYS, gates=True, jumps=2, skill=2, jump_from_hang=True)
    for p in targets:
        require(not city.approach(p, seen), f"Early jump from a hang at {p}")
    for role in ("prisonerr", "prisonerb", "hostage"):
        for p in city.starts[role]:
            escaped = city.search(p, jumps=2, skill=3, jump_from_hang=True)
            require(MARKET not in escaped and ESCORT_HALL not in escaped, f"Open cell at {p}")
    print(f"  jump_routes={sum(map(len, city.jump_edges().values()))}")


def doorway_lanes(city):
    # Two accessible sides may be two leaves of the same double door.
    # Require a straight route across the threshold except on tower turns.
    lane = city.walk - set(city.windows) - set(city.water)
    lane -= {p for p, actions in city.actions.items() if "crawl" in actions or "furniture" in actions}
    turns = {(78, 160, 2): {2, 4}, (83, 160, 3): {2, 8}}
    for p, door in city.doors.items():
        if door["type"].endswith("/shutter"):
            continue
        sides = set()
        for direction in STEP:
            q = offset(p, direction)
            if q in lane and all(q not in edges.get(p, ()) and p not in edges.get(q, ())
                                 for edges in (city.denied, city.crawl_edges)):
                sides.add(direction)
        clear = turns[p] <= sides if p in turns else ({1, 2} <= sides or {4, 8} <= sides)
        require(clear, f"No clear route across door at {p}, open sides {sorted(sides)}")

    # Both audience doors must serve every court start even with the floor
    # hatch open. Stay inside the hall and leave all furniture in place.
    starts = {p for points in city.starts.values() for p in points
              if 62 <= p[0] <= 70 and 154 <= p[1] <= 160 and p[2] == 2}
    require(len(starts) == 23, "Review throne room starts")
    inside = {p for p in lane if 62 <= p[0] <= 70 and 148 <= p[1] <= 160 and p[2] == 2}
    inside.discard((66, 156, 2))
    entry = (65, 148, 2)
    require(entry in inside, "West audience entrance blocked")
    queue = [entry]
    seen = {entry}
    for p in queue:
        for direction in STEP:
            q = offset(p, direction)
            if q not in inside or q in seen:
                continue
            if any(q in edges.get(p, ()) or p in edges.get(q, ()) for edges in (city.denied, city.crawl_edges)):
                continue
            seen.add(q)
            queue.append(q)
    missing = (starts | {(67, 148, 2)}) - seen
    require(not missing, f"Blocked court starts or entrance: {sorted(missing)}")
    print(f"  court_starts={len(starts)} connected_entries=2 hatch_excluded=1")


def audit_access(source=CITY):
    city = City(source, source.with_name("climbs.csv") if source.suffix == ".jsonl" else None)
    require(city.tile_count == 128 * 192 * 5, "Incomplete Hamlet city data")
    locks(city)
    routes(city)
    farm_routes(city)
    if city.dynamic:
        doorway_lanes(city)
        garrison_routes(city)
        cave_stores(city)
        village_stores(city)
        watch_yard(city)
        west_road(city)
        forest = source.with_name("forest.jsonl")
        if forest.is_file():
            forest_watch(city, City(forest))
        jump_checks(city)
    print(f"  doors={len(city.doors)} containers={len(city.boxes)} key_sites={len(city.keys)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("map", type=Path, nargs="?", default=CITY, help="Hamlet DMM or city.jsonl next to climbs.csv")
    try:
        audit_access(parser.parse_args().map)
    except AuditFailure as error:
        raise SystemExit(f"FAIL: {error}")
