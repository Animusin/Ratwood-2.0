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
FOOD = "reagent_containers/food/snacks/"
SUPPLIES = {
    (78, 157, 2): {"roguekey/tower": 1, "clothing/shoes/roguetown/shortboots": 1,
                   "clothing/suit/roguetown/shirt/robe/mage": 1, "clothing/head/roguetown/roguehood/mage": 1},
    (78, 160, 1): {"clothing/neck/roguetown/talkstone": 1, "reagent_containers/powder/spice": 1,
                   "clothing/mask/cigarette/pipe/westman": 1},
    (87, 116, 1): {"storage/roguebag": 3},
    (87, 116, 3): {"storage/roguebag": 3},
    (60, 95, 2): {"clothing/cloak/half/brown": 1, "clothing/shoes/roguetown/sandals": 1},
    (86, 98, 2): {"grown/log/tree/small": 2, "natural/bundle/stick": 2, "reagent_containers/glass/bucket": 1},
    (90, 122, 2): {"reagent_containers/glass/bowl": 5, "kitchen/spoon": 2},
    # Eastern ruins. The first three stores are public, the rest need the village key.
    (112, 132, 2): {"flint": 1, "reagent_containers/food/snacks/rogue/crackerscooked": 1},
    (117, 119, 2): {"storage/roguebag": 1, "natural/cloth": 1},
    (99, 112, 2): {"needle": 1, "natural/cloth": 1},
    (111, 110, 2): {"rogueore/silver": 1},
    (112, 104, 2): {"roguegem/yellow": 1},
    (101, 102, 2): {"herbseed/manabloom": 1, "alch/symphitum": 1},
    (97, 93, 2): {"ash": 1, "rogueore/silver": 1},
    (51, 149, 1): {FOOD + "rogue/crackerscooked": 1, "bedsheet/rogue/cloth": 2},
    (60, 145, 1): {FOOD + "rogue/meat/steak": 5, FOOD + "rogue/meat/bacon": 3},
    (60, 146, 1): {FOOD + "egg": 6, FOOD + "rogue/meat/poultry": 3},
    (73, 145, 1): {"candle/yellow": 2, "natural/cloth": 3, "reagent_containers/glass/cup/wooden": 2},
    (66, 117, 1): {"reagent_containers/glass/bottle/alchemical": 3, "herbseed/manabloom": 1,
                   "alch/symphitum": 1, "alch/urtica": 1, "reagent_containers/glass/bucket": 1},
    (77, 124, 1): {"reagent_containers/glass/bucket": 1},
    (78, 121, 1): {"reagent_containers/glass/bottle/alchemical": 6},
    (79, 121, 1): {"alch/symphitum": 1, "alch/urtica": 1, "alch/hypericum": 1, "alch/benedictus": 1},
    (49, 102, 2): {"roguekey/tailor": 1},
    (60, 122, 2): {"flashlight/flare/torch/lantern": 2},
    (70, 53, 2): {"grown/log/tree/stick": 5, "grown/log/tree/small": 3,
                  "reagent_containers/glass/bucket": 1},
    (77, 58, 3): {"natural/saddle": 1},
    (91, 130, 2): {"seeds/treesap": 1},
    (78, 160, 4): {"clothing/shoes/roguetown/shortboots": 1},
    (78, 159, 4): {"grown/log/tree/small": 2, "grown/log/tree/stick": 1,
                   "natural/bundle/stick": 1, "flint": 1},
}


# A generic support check would accept a scroll on a chair or a table
# completely masked by prison bars. Check the actual service counters.
DISPLAY = {
    (125, 39, 1): "bait",
    (52, 100, 1): "clothing/suit/roguetown/shirt/undershirt",
    (54, 102, 3): "natural/bundle/fibers",
    (108, 116, 1): "reagent_containers/glass/cup/wooden",
    (117, 101, 1): "storage/bag/tray",
    (99, 93, 2): "pestle",
    (58, 102, 3): "book/rogue/law",
    (60, 100, 3): "reagent_containers/glass/cup/silver",
    (71, 105, 4): "reagent_containers/glass/bottle/rogue/wine",
    (73, 154, 1): "book_crafting_kit",
    (73, 148, 1): "paper/scroll",
    (85, 74, 2): "paper/scroll",
    (74, 148, 1): "candle/yellow/lit",
    (75, 144, 1): "natural/cloth",
    (75, 145, 1): "candle/yellow",
    (118, 112, 1): "clothing/cloak/apron/waist/brown",
    (118, 113, 1): "reagent_containers/powder/salt",
}

# Both paper and rollie initializers scatter items unless a mapper opts out.
PLACED_OFFSETS = {
    (60, 75, 2): [(-3, 3)], (72, 75, 2): [(4, 3)],
    (60, 69, 2): [(-4, 2)], (72, 69, 2): [(3, 1)],
    (51, 100, 1): [(-7, 4)], (48, 109, 2): [(-3, 3)],
    (49, 113, 3): [(-5, 6)], (54, 111, 3): [(-4, 4)],
    (43, 113, 2): [(1, 2)], (68, 158, 2): [(-6, 7)], (55, 111, 3): [(5, 4)],
    (56, 111, 3): [(-6, 6)], (56, 110, 3): [(-5, -5)], (66, 161, 3): [(-6, 4)],
    (85, 74, 2): [(-5, 1)], (85, 74, 3): [(-6, 1)], (65, 117, 1): [(-7, 39), (-6, 26)],
    (60, 97, 1): [(1, 4)], (76, 91, 1): [(-7, 4)], (73, 100, 2): [(-5, 4)],
    (79, 95, 2): [(-6, 5)], (55, 95, 3): [(-4, 4)], (70, 106, 3): [(6, 4)],
    (71, 91, 3): [(-1, 3)], (61, 104, 4): [(-2, 4)], (80, 102, 4): [(-5, 4)],
    (75, 118, 1): [(1, 3)], (72, 119, 4): [(-3, 3)], (91, 125, 1): [(-7, 5)],
    (70, 118, 1): [(-6, 3)], (72, 118, 1): [(-6, 3)], (79, 126, 3): [(-6, 3)],
    (56, 156, 3): [(-6, 3)], (90, 125, 3): [(-8, 0)],
    (78, 136, 1): [(-9, -3)],
    (81, 161, 1): [(-7, 6), (-7, -6), (8, -6)],
}
OFFSET_TYPES = {ITEM + "paper", ITEM + "paper/scroll"} | {
    ITEM + "clothing/mask/cigarette/rollie/" + kind for kind in ("nicotine", "cannabis", "mindbreaker")
}


# A display stand can share a tile with clothes it failed to equip.
# Require actual containment in the post-init capture.
FITTINGS = {
    (48, 100, 1): {"clothing/suit/roguetown/shirt/tunic", "clothing/under/roguetown/tights"},
    (48, 101, 1): {"clothing/suit/roguetown/shirt/robe"},
    (48, 102, 1): {"clothing/suit/roguetown/armor/gambeson/light"},
    (51, 100, 3): {"clothing/shoes/roguetown/boots"},
    (62, 100, 2): {"clothing/suit/roguetown/shirt/undershirt/puritan"},
    (62, 101, 2): {"clothing/suit/roguetown/shirt/dress"},
    (62, 102, 2): {"clothing/suit/roguetown/shirt/robe/mage", "clothing/head/roguetown/roguehood/mage"},
    (76, 119, 1): {"clothing/suit/roguetown/shirt/undershirt", "clothing/under/roguetown/tights",
                   "clothing/cloak/apron"},
}


def check_fitting(pos, stands, items):
    wanted = Counter(ITEM + name for name in FITTINGS[pos])
    require(len(stands) == 1 and Counter(items) == wanted, f"Check mannequin at {pos}")


def check_display(pos, paths):
    require(any(path.startswith(STRUCT + "table/") for path in paths), f"Missing worktable at {pos}")
    if pos in ((73, 148, 1), (74, 148, 1)):
        require(STRUCT + "bars" in paths, f"Missing counter grille at {pos}")
    require(ITEM + DISPLAY[pos] in paths, f"Missing {DISPLAY[pos]} on worktable at {pos}")


def check_supply(pos, items, unlocked):
    require(unlocked, f"Missing or locked supply container at {pos}")
    for item, amount in SUPPLIES[pos].items():
        require(items[ITEM + item] >= amount, f"Expected {amount} {item} in storage at {pos}")


def loose_stock(pos, area, turf, paths):
    if area.startswith(RUINS) or not turf.startswith("/turf/open/floor/"):
        return
    if not area.startswith(DISTRICTS):
        # The farm, woodcutters and clinic open directly onto the generic
        # outdoors area. Include those streets without treating wilderness
        # and the abandoned cemetery as furnished town districts.
        x, y, z = pos
        if area != AREA + "outdoors" or z != 2 or not (37 <= x <= 110 and 46 <= y <= 107):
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
    for pos, offsets in PLACED_OFFSETS.items():
        props = [a.variables for a in city[pos].atoms if a.path in OFFSET_TYPES]
        placed = [(int(s.get("pixel_x", 0)), int(s.get("pixel_y", 0))) for s in props]
        require(all(s.get("keep_mapped_offset") == "1" for s in props)
                and sorted(placed) == sorted(offsets),
                f"Check item placement at {pos}")
    for pos in DISPLAY:
        check_display(pos, [a.path for a in city[pos].atoms])
    for pos in FITTINGS:
        paths = [a.path for a in city[pos].atoms]
        stands = [a for a in city[pos].atoms if a.path.startswith(STRUCT + "mannequin")]
        items = [p for p in paths if p.startswith(ITEM)]
        # The clinic apron only equips through the mannequin's cloak slot.
        items.extend(a.variables["mapping_cloak"] for a in stands if "mapping_cloak" in a.variables)
        check_fitting(pos, [a.path for a in stands], items)
    for pos in ((50, 149, 1), (52, 149, 1), (52, 147, 1)):
        require(any(a.path.startswith(STRUCT + "bed/") for a in city[pos].atoms), f"Lost bunk at {pos}")
    # These four notices cover two claimable homes and two watch buildings.
    # The OpenKeep sale prices do not correspond to a transaction in Stonekeep.
    for pos, label in (((43, 51, 2), "bakehouse"), ((68, 40, 2), "forge"),
                       ((89, 63, 2), "Master Warden"), ((64, 118, 2), "Watch kitchen")):
        signs = [a.variables.get("wrotesign", "") for a in city[pos].atoms
                 if a.path.startswith(STRUCT + "fluff/customsign")]
        require(len(signs) == 1 and label in signs[0] and "for sale" not in signs[0].lower(),
                f"Check residence notice at {pos}")
    for pos, tile in city.items():
        paths = [a.path for a in tile.atoms]
        if STRUCT + "bars" in paths and any(p.startswith(STRUCT + "table/") for p in paths):
            grille = next(a.variables for a in tile.atoms if a.path == STRUCT + "bars")
            require(grille.get("icon_state") == '"barsbent"' and grille.get("plane") == "-6"
                    and grille.get("layer") == "2.81", f"Check service grille over table at {pos}")
        if pos in SUPPLIES:
            unlocked = any(a.path.startswith(STRUCT + "closet/") and a.variables.get("locked", "0") == "0"
                           for a in tile.atoms)
            check_supply(pos, Counter(paths), unlocked)
        for item in loose_stock(pos, paths[-1], paths[-2], paths[:-2]):
            loose[pos, item] += 1
    require(not loose, f"Loose town stock needs furniture or storage: {loose.most_common(12)}")
    print("  loose_town_stock=0")


def audit_loaded_stock(capture):
    loose = Counter()
    pending = set(SUPPLIES)
    displays = set(DISPLAY)
    fittings = set(FITTINGS)
    mapped = set(PLACED_OFFSETS)
    with capture.open("rb") as lines:
        for line in lines:
            if b"/obj/item/" not in line:
                continue
            x, y, z, area, atoms = json.loads(line)
            pos = x, y, z
            if pos in fittings:
                stands = [a["type"] for a in atoms if a["type"].startswith(STRUCT + "mannequin")]
                check_fitting(pos, stands, [a["type"] for a in atoms if a.get("container") in stands])
                fittings.remove(pos)
            if pos in pending:
                containers = {a["type"] for a in atoms if a["type"].startswith(STRUCT + "closet/")
                              and not a.get("locked")}
                stored = Counter(a["type"] for a in atoms if a.get("container") in containers)
                check_supply(pos, stored, containers)
                pending.remove(pos)
            paths = [a["type"] for a in atoms[1:] if "container" not in a]
            if pos in mapped:
                props = [a for a in atoms if a["type"] in OFFSET_TYPES and "container" not in a]
                require(len(props) == len(PLACED_OFFSETS[pos]), f"Incorrect item count at {pos}")
                if any(s.get("view") for s in props):
                    placed = [tuple(s["view"][3:5]) for s in props if s.get("view")]
                    require(sorted(placed) == sorted(PLACED_OFFSETS[pos]), f"Item shifted at {pos}")
                mapped.remove(pos)
            if pos in displays:
                check_display(pos, paths)
                displays.remove(pos)
            for item in loose_stock(pos, area, atoms[0]["type"], paths):
                loose[(x, y, z), item] += 1
    require(not mapped, f"Missing positioned items in world capture at {mapped}")
    require(not displays, f"Missing worktables in world capture at {displays}")
    require(not fittings, f"Missing mannequins in world capture at {fittings}")
    require(not pending, f"Missing stock in world capture at {pending}")
    require(not loose, f"Loose stock after initialization: {loose.most_common(12)}")
    print("  loose_town_stock_after_init=0")
