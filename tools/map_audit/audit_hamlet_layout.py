"""Audit city furnishings, wall openings and stairs against the pre-port DMM."""

import argparse
from collections import defaultdict
from hashlib import sha256
import json
from pathlib import Path

from audit_housekeeping import audit_loaded_stock
from audit_smallforest import AuditFailure, require
from render_tgm import parse_tgm


SOURCE_SHA256 = "bb0e18eb7add53182357e710f86a2980750679fcef0b84d33aa4a2a0c8022531"
CITY = Path("_maps/map_files/roguetown/otherz/roguehamlet.dmm")
STRUCT = "/obj/structure/"
HULL = "/turf/closed/indestructible"
GROUPS = {"mineral_door", "roguetent", "ladder", "stairs", "roguewindow", "bed", "table", "chair", "roguethrone"}


WALL = "/turf/closed/wall/"
# Walls can remain solid yet lose brickwork or chimneys during conversion.
WALL_EQUIVALENTS = {
    WALL + "mineral/rogue/stonebrick/reddish": WALL + "mineral/rogue/stonebrick",
    WALL + "mineral/rogue/decostone/cand/reddish": WALL + "mineral/rogue/decostone/cand",
    WALL + "mineral/rogue/decostone/chimney": WALL + "mineral/rogue/decostone/fluffstone",
}
BOWSPRIT = {(122, y, 2) for y in range(75, 79)}
TRIM = {"bowsprit", "gilded prow", "bath inlet", "steam pipe", "guild crest", "mooring line",
        "cabin drape", "guild colours"}


def trim_kind(atom):
    if atom.path != STRUCT + "fluff/walldeco":
        return None
    name = atom.variables.get("name", "").strip('"')
    if name in TRIM:
        return name
    return None


def group(path):
    if path.startswith("/turf/closed"):
        return "closed"
    if path == "/obj/effect/spawner/roguemap/metal_bars":
        return "bars"
    if path == STRUCT + "roguemachine/vendor":
        return "merchant vendor"
    if path.startswith(STRUCT):
        name = path[len(STRUCT):].split("/")[0]
        if name in GROUPS:
            return name
        if name == "bars":
            for variant in ("grille", "pipe", "passage"):
                if path.startswith(STRUCT + "bars/" + variant):
                    return variant
            return "bars"
        if path.startswith(STRUCT + "fluff/railing"):
            return "railing"
    return None


def positions(tiles):
    result = defaultdict(set)
    for p, tile in tiles.items():
        made_bed = any(group(a.path) == "bed" for a in tile.atoms)
        for atom in tile.atoms:
            if atom.path.startswith(WALL):
                result["masonry"].add((*p, WALL_EQUIVALENTS.get(atom.path, atom.path)))
            if atom.path == STRUCT + "fluff/shipssprote":
                result["bowsprit"].add(p)
            if atom.path == STRUCT + "fluff/walldeco/bath/wallpipes":
                result["bath inlet" if p[2] == 1 else "steam pipe"].add(p)
            trim = trim_kind(atom)
            if trim:
                result[trim].add(p)
                v = atom.variables
                result["trim sprites"].add((*p, v["icon"].strip("'"), v["icon_state"].strip('"'),
                                            int(v.get("dir", 2)), int(v.get("pixel_x", 0)), int(v.get("pixel_y", 0))))
            if made_bed and atom.path.startswith("/obj/item/bedsheet/rogue/"):
                shift = tuple(int(atom.variables.get(k, 0)) for k in ("pixel_x", "pixel_y"))
                result["bedding"].add((*p, atom.path, *shift))
            if atom.path.startswith(HULL):
                result["ship"].add(p)
                if atom.variables.get("opacity") == "0" or atom.path == HULL + "/roguewindow":
                    result["ship windows"].add(p)
            if atom.path == STRUCT + "bars/shop":
                result["shop shutter"].add(p)
            kind = group(atom.path)
            if kind:
                result[kind].add(p)
                if kind in ("stairs", "railing"):
                    result["oriented " + kind].add((*p, int(atom.variables.get("dir", 2))))
    return result


def read(path):
    levels, size = parse_tgm(path)
    require(size == (128, 192, 5), f"Unexpected dimensions of {path}")
    return positions({(t.x, t.y, t.z): t for level in levels.values() for t in level})


# Minimum number of distinct occupied cells on each local Z. Stacked duplicate
# windows in OpenKeep must not count twice. A window and bars DO count separately.
MINIMUM = {
    # Three rock cells form the hive exit. One crypt wall now holds a door.
    "closed": (17442, 8849, 7096, 5976, 4907),
    "roguewindow": (7, 55, 83, 17, 2),
    "mineral_door": (112, 147, 59, 20, 6),
    "roguetent": (24, 19, 7, 3, 3),
    "bars": (74, 99, 11, 2, 0),
    "passage": (4, 14, 3, 3, 0),
    "grille": (0, 19, 21, 22, 9),
    "stairs": (58, 89, 59, 22, 10),
    "ladder": (15, 24, 23, 17, 4),
    "bed": (54, 47, 41, 8, 4),
    "table": (154, 140, 80, 18, 13),
    "chair": (91, 116, 61, 21, 4),
}


def audit_layout(actual):
    require(not actual["closed"].intersection({(117, 136, 1), (117, 137, 1), (116, 137, 1)})
            and (104, 105, 1) in actual["mineral_door"], "Check hive tunnel and crypt door")
    for kind, counts in MINIMUM.items():
        for z, minimum in enumerate(counts, 1):
            count = sum(p[2] == z for p in actual[kind])
            require(count >= minimum, f"Z{z} {kind}: {count} cells, expected at least {minimum}")
    for x, y in ((83, 123), (72, 92)):
        for z in (1, 2):
            require((x, y, z) not in actual["ladder"], f"Duplicate shortcut ladder at {(x, y, z)}")
    require(len(actual["bars"] & actual["roguewindow"]) >= 12, "Lost bars on glazed windows")
    require(actual["roguethrone"], "Lost the throne")
    # Items with both offsets zero are scattered by /obj/item/Initialize.
    linen = actual["bedding"]
    require(len({p[:3] for p in linen}) >= 65, "Missing bedding on a mapped bed")
    require(all(dx or dy for *_, dx, dy in linen), "Randomized bedsheet on a made bed")
    require(len(actual["ship"]) >= 94 and len(actual["ship windows"]) >= 17,
            "Check the hull, masts, seven windows and ten portholes")
    require(actual["bowsprit"] == BOWSPRIT, "Check the four sections of the ship's bowsprit")
    require({(82, 89, 1), (86, 89, 1)} <= actual["bath inlet"] and (72, 93, 4) in actual["steam pipe"],
            "Check bath and inn pipes")
    require({(49, 92, 3), (113, 176, 5), (117, 176, 5)} <= actual["guild crest"], "Check guild signs")
    require({(120, 64, 2), (115, 173, 5)} <= actual["table"], "Missing deck table or outpost work surface")
    stairs = actual["oriented stairs"]
    offsets = {1: (0, 1), 2: (0, -1), 4: (1, 0), 8: (-1, 0)}
    pairs = 0
    for x, y, z, direction in stairs:
        require(direction in offsets, f"Bad stair heading at {(x, y, z)}")
        dx, dy = offsets[direction]
        pairs += (x + dx, y + dy, z + 1, direction) in stairs
    require(pairs >= 94, f"Lost a stair connection: {pairs} of 94 pairs")
    for y in range(116, 121):
        kind = "table" if y % 2 else "bed"
        require((89, y, 2) in actual[kind], f"Missing church {kind} at (89,{y},2)")
    print("  " + " ".join(f"{k}={len(actual[k])}" for k in ("bed", "table", "chair", "roguewindow", "stairs")))


def compare(original, actual, label):
    messages = []
    for kind, points in original.items():
        lost = sorted(points - actual[kind])
        if lost:
            messages.append(f"{kind}: {len(lost)} missing, first locations {lost[:12]}")
    require(not messages, f"{label} layout differences: " + " | ".join(messages))


def check_reference(actual, source):
    require(sha256(source.read_bytes().replace(b"\r\n", b"\n")).hexdigest() == SOURCE_SHA256,
            "Expected the original OpenKeep 92e58e24d1 Hamlet, not a converted map")
    expected = read(source)
    expected["ladder"].update({(110, 158, 3), (110, 158, 4)})  # Mountain pass
    # Original sheet types and item offsets differ. Compare the beds themselves
    # to OpenKeep and check exact sheet placement against the loaded Hamlet map.
    expected.pop("bedding", None)
    # City entrance to the two-branch dungeon and its approach in former rock.
    expected["closed"] -= {(x, y, 1) for x in range(61, 69) for y in range(74, 78)}
    expected["closed"] -= {(68, 78, 1), (69, 76, 1), (69, 77, 1), (69, 78, 1)}
    # The spider burrow has a bent return tunnel and the sealed crypt has a keyed door.
    expected["closed"] -= {(117, 136, 1), (117, 137, 1), (116, 137, 1)}
    expected["chair"].remove((118, 115, 1))
    expected["chair"].add((119, 115, 1))
    for p in ((89, 126, 2), (90, 119, 1), (104, 105, 1)):
        expected["closed"].remove(p)
        expected["masonry"] = {entry for entry in expected["masonry"] if entry[:3] != p}
        expected["mineral_door"].add(p)
    # The watch platforms need a walkable grille next to the ladder. A
    # low rail or pipe could be jumped at the other three points.
    for p in ((62, 84, 4), (70, 84, 4)):
        expected["railing"].remove(p)
        expected["grille"].add(p)
    for p in ((63, 87, 3), (69, 87, 3), (53, 137, 2)):
        expected["pipe" if p[2] == 2 else "railing"].remove(p)
        expected["bars"].add(p)
    # Keep the animal enclosure, the Keeper's workstation and the passage
    # from the church door to the new bunks on the level below.
    expected["railing"].remove((88, 116, 2))
    expected["railing"].update((88, y, 2) for y in (118, 119, 120))
    # Multiple rail edges may share a tile. Compare the direction of every retained edge.
    expected["oriented railing"] = {entry for entry in expected["oriented railing"]
                                    if entry[:3] in expected["railing"]}
    expected["oriented railing"].update((88, y, 2, 8) for y in (118, 119, 120))
    # The two-tile reading bay projects east from the west gallery.
    # Require both relocated edges, both returns and all original corner rails.
    for y in (120, 121):
        expected["railing"].remove((71, y, 3))
        expected["oriented railing"].remove((71, y, 3, 8))
        expected["railing"].add((72, y, 3))
        expected["oriented railing"].add((72, y, 3, 8))
    expected["oriented railing"].update({(71, 119, 3, 1), (71, 122, 3, 2)})
    expected["table"].add((71, 120, 3))
    expected["chair"].add((71, 121, 3))
    # Retain the garrison worktable by the window, clear of the south stools.
    expected["table"].remove((78, 56, 2))
    expected["table"].add((77, 59, 2))
    # The bedside drawer used to be the only way around the chair back in room II.
    expected["bed"].remove((80, 102, 3))
    expected["bed"].add((78, 102, 3))
    expected["bed"].remove((89, 114, 3))
    expected["bed"].add((89, 115, 3))
    expected["table"].remove((89, 115, 3))
    expected["table"].add((89, 116, 3))
    for y in range(116, 121):
        kind = "table" if y % 2 else "bed"
        expected[kind].remove((89, y, 3))
        expected[kind].add((89, y, 2))
    expected["chair"].remove((51, 103, 3))
    expected["chair"].add((52, 103, 3))
    # Move the second watch-room stool beside its partner so the equipment
    # chest can occupy the corner, without blocking the entrance.
    expected["chair"].remove((60, 122, 2))
    expected["chair"].add((61, 121, 2))
    # The counter moved one square west so buyers can reach the machine
    # directly from the public aisle. The old machine cell holds the table.
    expected["merchant vendor"].remove((58, 100, 2))
    expected["merchant vendor"].add((57, 100, 2))
    expected["shop shutter"].add((57, 100, 2))
    expected["table"].remove((57, 100, 2))
    expected["table"].add((58, 100, 2))
    # Three active starts, the guild's workstations, the clinic cauldron,
    # bank machines and treasury key storage.
    expected["table"] -= {
        (46, 93, 2), (87, 75, 3), (90, 124, 1), (46, 91, 2), (49, 92, 1),
        (50, 92, 1), (66, 114, 1), (66, 150, 1), (80, 126, 3), (67, 160, 2),
    }
    compare(expected, actual, "OpenKeep")


def check_world(actual, capture):
    from audit_barriers import parts, pixels

    seen = defaultdict(set)
    with capture.open("rb") as lines:
        for line in lines:
            x, y, z, _, atoms = json.loads(line)
            turf = atoms[0]
            if turf["type"].startswith(("/turf/open/floor/", "/turf/open/water")):
                # Smoothed planks can be entirely overlays. A missing pool centre has neither.
                view = turf.get("view")
                require(view and any(pixels(k) for _, _, _, k in parts(view, 0, 0)),
                        f"Invisible floor or water at {(x, y, z)}: {turf['type']}")
            for atom in atoms:
                if atom["type"].startswith(WALL):
                    seen["masonry"].add((x, y, z, atom["type"]))
                if atom["type"] == STRUCT + "fluff/walldeco":
                    view = atom.get("view")
                    if view and any(pixels(k) for _, _, _, k in parts(view, 0, 0)):
                        seen["trim sprites"].add((x, y, z, *view[:5]))
                if atom["type"].startswith("/obj/item/bedsheet/rogue/") and "container" not in atom:
                    view = atom.get("view")
                    require(view and any(pixels(k) for _, _, _, k in parts(view, 0, 0)),
                            f"Invisible bedding at {(x, y, z)}")
                    seen["bedding"].add((x, y, z, atom["type"], *view[3:5]))
                kind = group(atom["type"])
                if kind and "container" not in atom:
                    p = x, y, z
                    if atom["type"] == STRUCT + "bars/shop":
                        seen["shop shutter"].add(p)
                    if atom["type"].startswith(HULL):
                        require(atom["density"], f"Non-solid hull at {p}")
                        seen["ship"].add(p)
                        if not atom.get("opacity"):
                            seen["ship windows"].add(p)
                    if kind in ("bed", "table", "chair", "roguethrone"):
                        view = atom.get("view")
                        require(view and any(pixels(k) for _, _, _, k in parts(view, 0, 0)),
                                f"No sprite for {atom['type']} at {p}")
                    seen[kind].add(p)
                    if kind in ("stairs", "railing"):
                        seen["oriented " + kind].add((*p, atom["dir"]))
    # The survey records the sprite, not the name of each wall decoration.
    compare({kind: points for kind, points in actual.items() if kind not in TRIM}, seen, "BYOND")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, help="Original OpenKeep 92e58e24d1 roguehamlet.dmm")
    parser.add_argument("--world", type=Path, help="Post-initialization city.jsonl from hamlet_survey.dm")
    args = parser.parse_args()
    try:
        layout = read(CITY)
        audit_layout(layout)
        if args.reference:
            check_reference(layout, args.reference)
        if args.world:
            check_world(layout, args.world)
            audit_loaded_stock(args.world)
    except AuditFailure as error:
        raise SystemExit(f"FAIL: {error}")
    print("OK Hamlet layout")
