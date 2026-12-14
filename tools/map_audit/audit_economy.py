"""Regression checks for Hamlet's quest regions, trade routes and hand-in tiles."""

from collections import Counter
from pathlib import Path
import re

from audit_smallforest import require
from render_tgm import Tile, spawn_blockers


def audit_economy(city: dict[tuple[int, int, int], Tile], forest: dict[tuple[int, int, int], Tile]) -> None:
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
    required = {"contractledger", "ministry_bureau", "steward_export", "ship_fulfillment",
                "vaultbank", "vaultbank/merchant", "vaultbank/bathhouse", "vaultbank/church",
                "vaultbank/innkeeper", "goldface/public", "headeater", "escrow", "escrow/tailor",
                "scrapper/smith", "scrapper/tailor"}
    require(required <= machines.keys(), f"Missing economic services: {required - machines.keys()}")
    print(f"  trade_roads={len(routes)} quest_sites={sum(spawners.values())} ledgers={machines['contractledger']}")
