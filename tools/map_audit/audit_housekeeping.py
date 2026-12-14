"""Check the initial placement of loose stock in inhabited parts of Hamlet."""

import json
from collections import Counter

from audit_smallforest import require


AREA = "/area/rogue/"
ITEM = "/obj/item/"
STRUCT = "/obj/structure/"
DISTRICTS = tuple(AREA + name for name in (
    "indoors", "under/town/basement", "outdoors/town/roguehamlet", "outdoors/exposed/manorgarri",
))
# The abandoned camps use indoor areas to shelter their scattered loot.
RUINS = AREA + "indoors/shelter/rtfield"
FURNITURE = tuple(STRUCT + name for name in (
    "table", "rack", "closet", "bookcase", "mannequin", "stone_rack", "bed", "chair",
))
# These item subtypes are freestanding fixtures, wildlife or ground cover.
GROUND = tuple(ITEM + name for name in (
    "roguebin", "roguestatue", "chair", "roguemachine/mastermail", "natural/rock", "natural/stone",
    "natural/poo", "natural/worms", "reagent_containers/food/snacks/smallrat",
    "reagent_containers/food/snacks/crow",
))
COOKWARE = {ITEM + "cooking/pan", ITEM + "reagent_containers/glass/bucket/pot"}

# Unlocked storage shared by new arrivals. Verify the contents in the
# container after the world loads, including the tailor's spare key.
SUPPLIES = {
    (66, 117, 1): {"reagent_containers/glass/bottle/alchemical": 3, "herbseed/manabloom": 1},
    (49, 102, 2): {"roguekey/tailor": 1},
    (60, 122, 2): {"flashlight/flare/torch/lantern": 2},
    (70, 53, 2): {"grown/log/tree/stick": 4, "reagent_containers/glass/bucket": 1},
    (91, 130, 2): {"seeds/treesap": 1},
}


def check_supply(pos, items, unlocked):
    require(unlocked, f"Missing or locked supply container at {pos}")
    for item, amount in SUPPLIES[pos].items():
        require(items[ITEM + item] >= amount, f"Expected {amount} {item} in storage at {pos}")


def loose_stock(area, turf, paths):
    if not area.startswith(DISTRICTS) or area.startswith(RUINS) or not turf.startswith("/turf/open/floor/"):
        return
    if any(path.startswith(FURNITURE) for path in paths):
        return
    for path in paths:
        if not path.startswith(ITEM) or path.startswith(GROUND):
            continue
        if path in COOKWARE and "/obj/machinery/light/rogue/hearth" in paths:
            continue
        if path == ITEM + "reagent_containers/glass/cup/wooden" and "/obj/machinery/artificer_table" in paths:
            continue
        # The steward prints the daily report at the terminal. The abandoned
        # basement also has a floor trap generated after the DMM loads.
        if path == ITEM + "paper/steward_report" and STRUCT + "roguemachine/steward" in paths:
            continue
        if path.startswith(ITEM + "restraints/legcuffs/beartrap/armed"):
            continue
        yield path


def audit_housekeeping(city):
    loose = Counter()
    for pos, tile in city.items():
        paths = [a.path for a in tile.atoms]
        if pos in SUPPLIES:
            unlocked = any(a.path.startswith(STRUCT + "closet/") and a.variables.get("locked", "0") == "0"
                           for a in tile.atoms)
            check_supply(pos, Counter(paths), unlocked)
        for item in loose_stock(paths[-1], paths[-2], paths[:-2]):
            loose[pos, item] += 1
    require(not loose, f"Loose town stock needs furniture or storage: {loose.most_common(12)}")
    print("  loose_town_stock=0")


def audit_loaded_stock(capture):
    loose = Counter()
    pending = set(SUPPLIES)
    with capture.open("rb") as lines:
        for line in lines:
            if b"/obj/item/" not in line:
                continue
            x, y, z, area, atoms = json.loads(line)
            pos = x, y, z
            if pos in pending:
                containers = {a["type"] for a in atoms if a["type"].startswith(STRUCT + "closet/")
                              and not a.get("locked")}
                stored = Counter(a["type"] for a in atoms if a.get("container") in containers)
                check_supply(pos, stored, containers)
                pending.remove(pos)
            paths = [a["type"] for a in atoms[1:] if "container" not in a]
            for item in loose_stock(area, atoms[0]["type"], paths):
                loose[(x, y, z), item] += 1
    require(not pending, f"Missing stock in world capture at {pending}")
    require(not loose, f"Loose stock after initialization: {loose.most_common(12)}")
    print("  loose_town_stock_after_init=0")
