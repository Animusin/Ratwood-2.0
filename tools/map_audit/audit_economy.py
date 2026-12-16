"""Regression checks for Hamlet's quest regions, trade routes and hand-in tiles."""

from collections import Counter
from pathlib import Path
import re

from audit_fixtures import BANK_SITES
from audit_smallforest import require
from render_tgm import Tile, spawn_blockers


def audit_starter_stock(city):
    """Check that the inputs are in the intended storage, not merely somewhere on the map."""
    grain = "reagent_containers/food/snacks/grown/wheat"
    supplies = {
        (53, 66, 2): {"seeds/wheat": 8, "seeds/wheat/oat": 2},
        (54, 66, 2): {"seeds/apple": 2, "seeds/plum": 1, "seeds/pear": 1},
        (53, 63, 2): {"seeds/potato": 3, "seeds/onion": 2, "seeds/cabbage": 2},
        (55, 63, 2): {grain: 2, "millstone": 1, "kitchen/rollingpin": 1},
        (42, 93, 2): {"rogueore/coal": 4, "rogueore/iron": 4, "ingot/iron": 6},
        (47, 93, 2): {"ingot/bronze": 8, "ingot/tin": 2, "roguegear/bronze": 8},
        (49, 102, 2): {"natural/bundle/curred_hide": 1, "needle": 1},
        (59, 102, 2): {"ingot/copper": 2, "roguegear/bronze": 2},
        (60, 104, 2): {"natural/bundle/plank": 2, "natural/bundle/cloth": 1},
        (66, 117, 1): {"pestle": 1, "reagent_containers/glass/mortar": 1, "recipe_book/alchemy": 1,
                       "natural/bundle/cloth/bandage/full": 2, "flint": 1, "alch/symphitum": 1,
                       "alch/urtica": 1, "alch/hypericum": 1, "alch/benedictus": 1,
                       "reagent_containers/glass/bucket": 1},
        (77, 124, 1): {"reagent_containers/glass/bucket": 1},
        (78, 121, 1): {"reagent_containers/glass/bottle/alchemical": 6},
        (79, 121, 1): {"alch/symphitum": 1, "alch/urtica": 1, "alch/hypericum": 1, "alch/benedictus": 1},
        (77, 99, 1): {"soap/bath": 4, "reagent_containers/glass/bucket": 2},
        (80, 156, 4): {"reagent_containers/glass/mortar": 1, "reagent_containers/glass/bucket": 1,
                       "reagent_containers/glass/bottle/alchemical": 4},
        (81, 104, 1): {grain: 4, "millstone": 1, "kitchen/rollingpin": 1},
        (90, 122, 2): {grain: 2, "reagent_containers/food/snacks/grown/oat": 2, "kitchen/rollingpin": 1},
        (60, 143, 1): {grain: 4, "millstone": 1, "kitchen/rollingpin": 1},
    }
    for (x, y, z), minimum in supplies.items():
        tile = city[x, y, z]
        containers = [a for a in tile.atoms if a.path.startswith("/obj/structure/closet/crate/")]
        require(len(containers) == 1 and containers[0].variables.get("opened") not in ("1", "TRUE"),
                f"Missing closed stock container at {(x, y, z)}")
        items = Counter(a.path.removeprefix("/obj/item/") for a in tile.atoms if a.path.startswith("/obj/item/"))
        missing = Counter(minimum) - items
        require(not missing, f"Missing supplies at {(x, y, z)}: {missing}")
        require(sum(items.values()) <= 30, f"Overfilled stock container at {(x, y, z)}")
        neighbors = [city[x + dx, y + dy, z] for dx, dy in ((1, 0), (0, 1), (-1, 0), (0, -1))]
        require(any(not spawn_blockers(t) and t.atoms[-2].path.startswith("/turf/open/floor/")
                    for t in neighbors), f"Inaccessible stock at {(x, y, z)}")
    # The abbey quern belongs on the worktop beside the grain chest.
    # Check the free approach to the mill and the water next to the ovens.
    for pos, tools in {
        (89, 122, 2): {"/obj/structure/table/wood/poor", "/obj/item/millstone"},
        (90, 125, 2): {"/obj/structure/fermentation_keg/water", "/obj/machinery/light/rogue/candle/r"},
        (90, 123, 2): {"/obj/structure/roguemachine/scomm/r"},
    }.items():
        paths = Counter(a.path for a in city[pos].atoms)
        require(all(paths[t] == 1 for t in tools), f"Check abbey kitchen at {pos}")
    for pos in ((89, 123, 2), (89, 125, 2)):
        require(not spawn_blockers(city[pos]) and city[pos].atoms[-2].path.startswith("/turf/open/floor/"),
                f"Blocked abbey work area at {pos}")
    # Keep one full crop-to-loaf workflow on the farm. Empty brewing
    # barrels are distinct from the filled barrel supplying the field.
    farm = {
        (46, 69, 2): "/obj/machinery/light/rogue/lanternpost",
        (47, 70, 2): "/obj/structure/composter/halffull",
        (47, 71, 2): "/obj/structure/composter/halffull",
        (54, 68, 2): "/obj/structure/fermentation_keg/water",
        (56, 68, 2): "/obj/structure/fermentation_keg",
        (58, 68, 2): "/obj/structure/fermentation_keg",
        (56, 92, 2): "/obj/structure/roguemachine/stockpile",
        (61, 91, 2): "/obj/structure/roguemachine/atm",
        (60, 105, 2): "/obj/structure/roguemachine/goldface/public",
        (56, 63, 2): "/obj/structure/table/wood/poor",
        (55, 66, 2): "/obj/machinery/light/rogue/oven/south",
        (49, 64, 2): "/obj/item/reagent_containers/glass/bucket",
        (45, 64, 2): "/obj/structure/well",
    }
    for pos, kind in farm.items():
        require(any(a.path == kind for a in city[pos].atoms), f"Missing farm supply {kind} at {pos}")
    for x in (48, 49):
        plot = city[x, 70, 2]
        require(plot.atoms[-2].path == "/turf/open/floor/rogue/dirt" and not spawn_blockers(plot),
                f"Check the wheat plot at {(x, 70, 2)}")
    require(any(a.path == "/obj/structure/roguemachine/vendor/mobile"
                and a.variables.get("keycontrol") == '"farm"' and a.variables.get("anchored") == "1"
                for a in city[57, 68, 2].atoms), "Park the cart with the farm key by the brewhouse")
    honey = sum(a.path == "/obj/item/reagent_containers/food/snacks/rogue/honey"
                for tile in city.values() for a in tile.atoms)
    require(honey == 4, f"Recheck the spider caves' honey supply: {honey}")
    for x, y, kind in ((80, 123, "/obj/structure/fermentation_keg/water"),
                       (66, 114, "/obj/machinery/light/rogue/cauldron"),
                       (78, 119, "/obj/machinery/light/rogue/cauldron")):
        require(any(a.path == kind for a in city[x, y, 1].atoms), f"Missing clinic supply at {x},{y},1")
    dispensary = city[68, 114, 1]
    require(any(a.path == "/obj/structure/roguemachine/potionseller"
                and a.variables.get("keycontrol", "").strip('"') == "physician"
                for a in dispensary.atoms) and dispensary.atoms[-2].path.startswith("/turf/closed/wall/"),
            "The public potion seller must use the physician key and retain its counter wall")
    for x in (67, 69):
        tile = city[x, 114, 1]
        require(not spawn_blockers(tile) and tile.atoms[-2].path.startswith("/turf/open/floor/"),
                f"Blocked dispensary contact at {(x, 114, 1)}")
    # A loom and anvil used to occupy the entire connecting aisle. In game
    # both are dense and leave the north forge with no tile to operate it from.
    for x, y in ((43, 94), (44, 94), (45, 94), (46, 94), (46, 95)):
        tile = city[x, y, 1]
        require(not spawn_blockers(tile) and tile.atoms[-2].path.startswith("/turf/open/floor/")
                and not any(a.path.startswith(("/obj/machinery/loom", "/obj/machinery/anvil",
                                               "/obj/machinery/tanningrack")) for a in tile.atoms),
                f"Blocked forge approach at {(x, y, 1)}")
    print(f"  provisioned_stores={len(supplies)} honey={honey}")


def audit_economy(city: dict[tuple[int, int, int], Tile], forest: dict[tuple[int, int, int], Tile]) -> None:
    audit_starter_stock(city)
    def source(path: str) -> str:
        return Path(path).read_text(encoding="utf-8")

    def clear(tile: Tile | None) -> bool:
        if not tile or spawn_blockers(tile):
            return False
        return tile.atoms[-2].path.startswith("/turf/open/floor/") and not any(
            a.path.startswith(("/obj/structure/bookcase", "/obj/structure/flora/newtree",
                               "/obj/structure/roguemachine/", "/obj/structure/stairs"))
            for a in tile.atoms
        )

    adjustment = source("_maps/map_files/roguetown/otherz/map_adjustment_roguehamlet.dm")
    defines = source("code/__DEFINES/economy/regional_threat.dm")
    names = dict(re.findall(r'^#define (THREAT_REGION_\w+) "([^"]+)"', defines, re.M))
    grove, mountain = "THREAT_REGION_AZURE_GROVE", "THREAT_REGION_MOUNT_DECAP"
    regions = set(re.findall(r"^\s*(THREAT_REGION_\w+)\s*,?\s*$", adjustment, re.M))
    require(regions == {grove, mountain}, f"Check Hamlet's threat region coverage: {regions}")
    trades = source("code/controllers/subsystem/rogue/economy/economic_region.dm")
    roads = set(re.findall(r"^\s*region_id\s*=\s*(TRADE_REGION_\w+)", trades, re.M))
    routes = dict(re.findall(r"(TRADE_REGION_\w+)\s*=\s*(THREAT_REGION_\w+)", adjustment))
    require(roads == routes.keys(), f"Missing or obsolete trade roads: {roads ^ routes.keys()}")
    require(set(routes.values()) == regions, f"Unexpected blockade destinations: {routes}")
    for posting in ("QUEST_TOWNER_SMITH_CARAVAN", "QUEST_TOWNER_MINER_OREVEIN"):
        require(re.search(rf"{posting}\s*=\s*list\(\s*{mountain}\s*\)", adjustment),
                f"{posting} needs a region that accepts towner postings")

    spawners = Counter()
    machines = Counter()
    for tiles in (city, forest):
        for pos, tile in tiles.items():
            for atom in tile.atoms[:-2]:
                if atom.path.startswith("/obj/effect/landmark/quest_spawner/"):
                    region = atom.variables.get("region", "").strip('"')
                    if not region and tile.atoms[-1].path == "/area/rogue/outdoors/woods":
                        region = names[grove]
                    require(region in (names[grove], names[mountain]), f"Unbound quest spawner at {pos}")
                    require(clear(tile), f"Obstructed quest spawner at {pos}")
                    spawners[region, atom.path.rsplit("/", 1)[-1]] += 1
                elif atom.path.startswith("/obj/structure/roguemachine/"):
                    machine = atom.path.removeprefix("/obj/structure/roguemachine/")
                    machines[machine] += 1
                    if machine in BANK_SITES:
                        expected = BANK_SITES[machine]
                        require(tiles is city and pos == expected, f"Misplaced {machine} at {pos}")
                        require(atom.variables.get("dir", "2") in ("2", "SOUTH"),
                                f"{machine} must face south at {pos}")
                        require(clear(city.get((tile.x, tile.y - 1, tile.z))),
                                f"Blocked operator tile south of {machine} at {pos}")
                        if machine == "vaultbank":
                            require(tile.atoms[-1].path == "/area/rogue/indoors/town/vault",
                                    f"Crown JAWBANK outside the vault at {pos}")
                    if machine == "contractledger":
                        require(clear(tiles.get((tile.x, tile.y - 1, tile.z))), f"Blocked ledger hand-in at {pos}")
                    if machine == "steward_export":
                        require(tile.atoms[-1].path == "/area/rogue/indoors/town/warehouse",
                                f"Export machine outside warehouse at {pos}")

    # Three extra combat contracts at peak population. Keep separate defense sites
    # so a full pool cannot consume the last blockade slot.
    for region, capacity in ((names[grove], 5 + 3 + 3), (names[mountain], 3 + 3 + 2)):
        require(spawners[region, "generic"] >= capacity, f"Too few general quest sites in {region}")
        require(spawners[region, "defense"] >= 1, f"No dedicated blockade site in {region}")
    for machine in BANK_SITES:
        require(machines[machine] == 1, f"Expected exactly one {machine}")
    # A diagonal click from the public side used to hit the locked swing
    # door at (58,99). The machine needs clear approaches on both sides.
    counter = {a.path for a in city[57, 100, 2].atoms}
    require({"/obj/structure/roguemachine/vendor", "/obj/structure/bars/shop"} <= counter,
            "Missing merchant machine or grille at the public counter")
    require(all(clear(city[57, y, 2]) for y in (99, 101)), "Blocked merchant counter")
    require(any(a.path == "/obj/structure/mineral_door/swing_door" and
                a.variables.get("lockid") == '"shop"' and a.variables.get("locked") in ("1", "TRUE")
                for a in city[58, 99, 2].atoms), "Keep the staff entrance locked")
    for index, (x, y) in enumerate(((63, 77), (69, 75), (63, 69), (69, 71)), 1):
        stall = city[x, y, 2]
        controls = [a.variables.get("keycontrol") for a in stall.atoms
                    if a.path == "/obj/structure/roguemachine/vendor"]
        require(controls == [f'"stall{index}"'], f"Check control key for stall {index}")
        require(all(clear(city[x + dx, y, 2]) for dx in (-1, 1)), f"Blocked stall {index}")
    # Each purchase at the tavern must correspond to one existing room.
    require(machines["vendor/innhamlet"] == 1 and not machines["vendor/inn"] and not machines["vendor/innrockhill"],
            "Hamlet needs its own inn inventory")
    rooms = Counter()
    for tile in city.values():
        for atom in tile.atoms:
            if not atom.path.startswith("/obj/structure/mineral_door/"):
                continue
            lock = atom.variables.get("lockid", "").strip('"')
            if re.fullmatch(r"(room|fancy)[ivx]+", lock):
                require(atom.variables.get("locked") in ("1", "TRUE"), f"Guest room starts unlocked: {lock}")
                rooms[lock] += 1
    require(rooms == Counter(("roomi", "roomii", "roomiii", "roomiv", "roomv", "roomvi", "fancyi")),
            f"Review the Hamlet inn keys and prices for {rooms}")
    required = {"contractledger", "ministry_bureau", "steward_export", "ship_fulfillment",
                "vaultbank", "vaultbank/merchant", "vaultbank/bathhouse", "vaultbank/church",
                "vaultbank/innkeeper", "goldface/public", "headeater", "escrow", "escrow/tailor",
                "scrapper/smith", "scrapper/tailor"}
    require(required <= machines.keys(), f"Missing economic services: {required - machines.keys()}")
    print(f"  trade_roads={len(routes)} quest_sites={sum(spawners.values())} ledgers={machines['contractledger']}")
