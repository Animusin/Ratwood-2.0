#!/usr/bin/env python3
"""Compare the Hamlet spawn stack with a trusted Git tree, without checking it out.

Run from the root with mapmerge2's bidict dependency available. Coordinates in
maps.csv are LOCAL to each source DMM. Optional server logs use WORLD coordinates.
Do not expose these inventories to players; they include antagonist hideouts.
"""
from __future__ import annotations

import argparse
from collections import Counter
import csv
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.mapmerge2.dmm import DMM, parse_map_atom

BASE = "4b539afaad82ed03deaa329a7a19bffa2f1745a1"
HAMLET = "_maps/roguehamlet.json"
DUNGEON = "_maps/map_files/otherz/hamlet_dungeon.json"
CENTCOM = "_maps/map_files/generic/CentCom.dmm"
START = "/obj/effect/landmark/start/"
DREAM = START + "adventurerlate/hamlet"
RULES = re.compile(
    r"(^code/(controllers/subsystem/(job|migrants)\.dm|controllers/subsystem/rogue/"
    r"(role_class_handler|questpool)/|datums/(migrants/|outfit\.dm)|modules/(jobs/|"
    r"antagonists/|events/|deathsdoor/|vampire_neu/|mob/dead/|roguetown/roguemachine/questing/)|"
    r"game/objects/(effects/landmarks|items/rogueitems/keyrings?)\.dm|"
    r"(_globalvars|__DEFINES)/migrants\.dm)|^modular_deserttown/(jobs/|desertspawns\.dm)"
    r"|/structures/(traveltile|mineral_doors)\.dm$|map_adjustment.*\.dm$|/ghost_roles?/|/mob_spawn/|/keys\.dm$)"
)
MAP_FIELDS = ["map", "x", "y", "z", "kind", "type", "variables", "turf", "area"]


def git(*args: str) -> bytes:
    return subprocess.check_output(["git", *args])


def output(path: Path, fields: list[str], rows):
    with path.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


def category(path: str) -> str | None:
    if path.startswith(START):
        return "start"
    if path.startswith("/obj/effect/landmark/"):
        return "landmark"
    if path.startswith(("/obj/structure/fluff/traveltile", "/obj/structure/dungeon_entry",
                        "/obj/structure/dungeon_exit", "/obj/structure/vampire/portalmaker")):
        return "portal"
    if path.startswith(("/mob/", "/obj/effect/mob_spawn", "/obj/structure/closet/crate/coffin/vampire",
                        "/obj/structure/spawner/", "/obj/structure/bonepile", "/obj/effect/spawner/mob")):
        return "npc"
    if path.startswith(("/obj/item/roguekey", "/obj/item/storage/keyring")):
        return "key"
    if path.startswith("/obj/effect/spawner/"):
        return "generator"
    return None


def spawn_rules(data: bytes) -> str:
    """Compare spawn behavior separately from the map's population policy.

    Maxima, placement, special cases, overrides and all equipment code remain
    covered. The separate population tests exercise the cap calculation.
    """
    source = data.decode("utf-8-sig").replace("\r\n", "\n")
    # A teleporter ward inherits the entire area, including its spawn rules.
    # Match the exact two-line declaration so extra overrides fail the audit.
    source = re.sub(r"(?m)^/area/rogue/(?:\w+/)*hamlet_ward\n\tnoteleport = TRUE$", "", source)
    lines = source.splitlines()
    result = []
    skip = False
    for line in lines:
        if line.startswith("/"):
            skip = line.startswith((
                "/datum/map_adjustment/template/rockhill/roguehamlet/proc/configure_town_slots(",
                "/datum/job/proc/get_default_position_limit(",
            ))
        if skip or not line.strip() or line.lstrip().startswith("//"):
            continue
        if line.strip() in {"var/list/population_limits", "if(!CONFIG_GET(flag/hamlet_static_slots))",
                            "configure_town_slots()"}:
            continue
        # AssignRole now rechecks the same availability guard for the town
        # roster. Keep the existing latejoin and subscriber conditions covered.
        if line.strip() == ("if((latejoin || job.supports_scientist_slot_bypass() || "
                            "job.population_limits) && "
                            "!has_available_position(job, player, latejoin, TRUE))"):
            line = line.replace(" || job.population_limits", "")
        result.append(line.rstrip())
    return hashlib.sha256("\n".join(result).encode()).hexdigest()


def snapshot(ref: str | None, out: Path) -> list[dict]:
    out.mkdir(exist_ok=True, parents=True)

    def read(path):
        return git("cat-file", "blob", f"{ref}:{path}") if ref else Path(path).read_bytes()

    config = json.loads(read(HAMLET))
    configs = {path: json.loads(read(path)) for path in [HAMLET, *config["other_z"], DUNGEON]}
    paths = [CENTCOM] + ["_maps/" + c["map_path"] + "/" + c["map_file"] for c in configs.values()]
    if len(set(paths)) != len(paths):
        raise ValueError("Duplicate map on the Hamlet stack")
    (out / "configs.json").write_text(json.dumps(configs, indent=2, sort_keys=True), encoding="utf-8")
    rows = []
    for path in paths:
        dmm = DMM.from_bytes(read(path).replace(b"\r\n", b"\n"))
        selected = {}
        for key, atoms in dmm.dictionary.items():
            items = []
            for atom in atoms:
                kind = category(atom.partition("{")[0])
                if kind:
                    atom_type, overrides = parse_map_atom(atom)
                    items.append((kind, atom_type, json.dumps(overrides, sort_keys=True)))
            if items:
                selected[key] = items
        for (x, y, z), key in dmm.grid.items():
            if key not in selected:
                continue
            turf, area = dmm.dictionary[key][-2:]
            for kind, atom_type, variables in selected[key]:
                rows.append(dict(map=Path(path).name, x=x, y=y, z=z, type=atom_type,
                                 kind=kind, variables=variables, turf=turf, area=area))
        counts = Counter(r["kind"] for r in rows if r["map"] == Path(path).name)
        print(f"  {Path(path).name} {dict(counts)}")
    output(out / "maps.csv", MAP_FIELDS, rows)
    # Blob IDs are content fingerprints. A modified worktree file must be
    # read from disk, even when it has not been staged.
    tree = (git("ls-tree", "-r", ref) if ref else git("ls-files", "-s")).decode().splitlines()
    rules = {}
    changed = set() if ref else set(git("diff", "--name-only").decode().splitlines())
    for line in tree:
        prefix, path = line.split("\t", 1)
        if path.endswith(".dm") and RULES.search(path):
            if path in changed:
                if not Path(path).is_file():
                    continue
                rules[path] = git("hash-object", "--", path).decode().strip()
            else:
                rules[path] = prefix.split()[2 if ref else 1]
    if not ref:
        for path in git("ls-files", "--others", "--exclude-standard").decode().splitlines():
            if path.endswith(".dm") and RULES.search(path):
                rules[path] = git("hash-object", "--", path).decode().strip()
    for path in ["code/modules/jobs/job_types/_job.dm", "code/controllers/subsystem/job.dm",
                 "_maps/map_files/roguetown/otherz/map_adjustment_roguehamlet.dm"]:
        if path in rules:
            rules[path] = "spawn-only/" + spawn_rules(read(path))
    (out / "rules.json").write_text(json.dumps(rules, indent=2, sort_keys=True), encoding="utf-8")
    return rows


def compare(pre, post, out):
    failures = []
    for stage, rows in [("pre", pre), ("post", post)]:
        starts = [(r["map"], r["x"], r["y"], r["z"]) for r in rows if r["type"] == DREAM]
        if len(set(starts)) != 50 or len(starts) != 50 or any(p[0] != "advspawnhamlet.dmm" for p in starts):
            failures.append(f"{stage} lost one or more distinct dream seats")
    for filename in ["configs.json", "rules.json"]:
        old, new = (json.loads((out / stage / filename).read_text(encoding="utf-8")) for stage in ("pre", "post"))
        for path in sorted(old.keys() | new.keys()):
            if old.get(path) == new.get(path):
                continue
            # Only this exact pair of Git blobs differs by the nine lines
            # that mark vacant services in LateChoices. Keep both IDs in
            # rules.json and flag any further edit, even in the same proc.
            if (filename == "rules.json" and path == "code/modules/mob/dead/new_player/new_player.dm"
                    and old.get(path) == "70cdd5f544d2cdc4da9a1d35693e19ab7f44bc09"
                    and new.get(path) == "1c26638ce3091d0b56acee3852dd5bf1ff804d2a"):
                print(f"  Reviewed LateChoices service labels in {path}")
                continue
            # Pin the complete job files. The only changes here are the global minima.
            if filename == "rules.json" and (path, old.get(path), new.get(path)) in {
                ("code/modules/jobs/job_types/roguetown/adventurer/adventurer.dm",
                 "8c9fe0a7ae9e3ede7ecca99ef64f6b124f581f64", "c380d45d11651ad2b60a4e1094c5178153f70738"),
                ("code/modules/jobs/job_types/roguetown/mercenaries/mercenary.dm",
                 "04ffabf5a154f870721d841d8f400d564c7d202b", "9f91b589f683ab794fe5928fe5973d37dc5ba4b6"),
            }:
                print(f"  Reviewed global minimum in {path}")
                continue
            # Forest skill fallback, ruler display title, disabled court slave
            # and increased caps for the three jobs with new start landmarks.
            if (filename == "rules.json" and path == "_maps/map_files/roguetown/otherz/map_adjustment_roguehamlet.dm"
                    and old.get(path) == "spawn-only/188f2c70f913fca0e9816f8962ed27badd4d2aaee5bd1e98529a70ddc5f2061c"
                    and new.get(path) == "spawn-only/2806da9cc378525d97a1ea562eca8e296b1b42e4573c553b87541663834ceacd"):
                print(f"  Reviewed Hamlet roster and forest skill lookup in {path}")
                continue
            # Dispatch the unchanged chooser only if its human still exists.
            if (filename == "rules.json" and path == "code/modules/jobs/job_types/roguetown/roguetown.dm"
                    and old.get(path) == "b87465018ce79a5e4d5abc0a233ef23e5c4e3a36"
                    and new.get(path) == "0f761497ee1c7f85b18a319ea90468f5302b0e70"):
                print(f"  Reviewed delayed character guard in {path}")
                continue
            # The delayed overflow callback rejects deleted items/destinations.
            # No changes to the outfit table, insertion order, timer or valid moves.
            if (filename == "rules.json" and path == "code/datums/outfit.dm"
                    and old.get(path) == "fd7eff05fcd8d907acde73859275b6987e24c6ee"
                    and new.get(path) == "f88b8bade42a66dab953b41c73fd2100dcf25e5e"):
                print(f"  Reviewed delayed storage guard in {path}")
                continue
            failures.append(f"Review rule change in {path}")
    fields = MAP_FIELDS[:7]
    before, after = (Counter(tuple(r[k] for k in fields) for r in rows) for rows in [pre, post])
    # Three guards stay in the same rooms but start clear of the door swing.
    # Require both endpoints of each move, including exact type and variables.
    moves = {"missing": Counter(), "new": Counter()}
    for species, old, new in (
        ("skeleton/npc/cultist", (29, 110), (28, 110)),
        ("elf/dark/drowraider", (113, 88), (112, 89)),
        ("elf/dark/drowraider", (115, 83), (114, 83)),
    ):
        for action, point in (("missing", old), ("new", new)):
            moves[action]["smallforest.dmm", *point, 1, "npc",
                          "/mob/living/carbon/human/species/" + species, "{}"] += 1
    # Reuse the north forest landing for all three addresses. The first
    # already had four forest pads, two of which now serve channels 2 and 3.
    for kind, here, there, old, new in (
        ("bandit", "banditexit", "banditin", (4, 135, 2), None),
        ("bandit", "banditexit", "banditin", (110, 128, 2), None),
        ("bandit", "banditexit", "banditin", (113, 128, 2), None),
        ("bandit", "banditexit2", "banditin2", (4, 136, 2), (110, 128, 2)),
        ("bandit", "banditexit3", "banditin3", (4, 137, 2), (113, 128, 2)),
        ("wretch", "wretchout1", "wretchin1", (123, 57, 3), (76, 125, 2)),
        ("wretch", "wretchout2", "wretchin2", (121, 58, 3), (86, 122, 2)),
    ):
        variables = json.dumps({"aportalgoesto": f'"{there}"', "aportalid": f'"{here}"'}, sort_keys=True)
        portal = ("portal", "/obj/structure/fluff/traveltile/" + kind, variables)
        source = "smallforest.dmm" if old[1] == 128 else "roguehamlet.dmm"
        moves["missing"][source, *old, *portal] += 1
        if new:
            moves["new"]["smallforest.dmm", *new, *portal] += 1
    for x, direction in ((64, "4"), (68, "8")):
        moves["missing"]["roguehamlet.dmm", x, 155, 2, "start", START + "dt/courtslave",
                         json.dumps({"dir": direction})] += 1
    for role, points in {
        "monk": [(71, 125, 2), (72, 125, 2), (75, 125, 2)],
        "templar": [(80, 125, 3)],
        "wapprentice": [(81, 159, 2)],
    }.items():
        for point in points:
            moves["new"]["roguehamlet.dmm", *point, "start", START + role, "{}"] += 1
    # Keep both reserve pairs off the escort route, one of each per locked cell.
    for role, old, new in (
        ("prisonerb", (54, 154), (52, 154)),
        ("prisonerb", (56, 154), (56, 156)),
        ("hostage", (54, 153), (50, 153)),
        ("hostage", (55, 152), (57, 158)),
    ):
        for action, point in (("missing", old), ("new", new)):
            moves[action]["roguehamlet.dmm", *point, 1, "start", START + role, "{}"] += 1
    # Permanent encounters are pinned to individual tiles in each source map.
    encounters = Counter(
        ("smallforest.dmm", x, y, 1, "npc", "/mob/living/carbon/human/species/" + species, "{}")
        for species, positions in (
            ("goblin/npc/cave", [(22, 85), (29, 82), (32, 82), (21, 74)]),
            ("goblin/npc/large/cave", [(28, 75)]),
            ("skeleton/npc/cultist", [(104, 65)]),
            ("skeleton/npc/miner", [(113, 63), (116, 64), (114, 55)]),
        ) for x, y in positions
    )
    encounters.update(
        ("roguehamlet.dmm", x, y, 1, "npc", "/mob/living/carbon/human/species/" + species, "{}")
        for species, positions in (
            ("goblin/npc/cave", [(18, 105), (15, 110), (21, 113), (21, 117), (18, 122)]),
            ("goblin/npc/large/cave", [(13, 125)]),
            ("goblin/npc/sea", [(88, 43), (91, 34)]),
            ("goblin/npc/large/sea", [(96, 36)]),
            ("skeleton/npc/easy", [(110, 104)]),
            ("skeleton/npc/medium", [(103, 120), (114, 116), (117, 118)]),
        ) for x, y in positions
    )
    # Keep one looter inside a locked house, away from the adventurer arrival.
    encounters.update(
        ("roguehamlet.dmm", x, y, 2, "npc", "/mob/living/carbon/human/species/orc/npc/footsoldier", "{}")
        for x, y in ((105, 136), (111, 116), (113, 103))
    )
    # Reinforcements and replenishing ghost sources. Keep boss overrides explicit.
    human = "/mob/living/carbon/human/species/"
    animal = "/mob/living/simple_animal/hostile/"
    boss_overrides = {
        ('roguehamlet.dmm', 18, 126, 1): {
            "name": '"Tithebreaker"',
            "desc": '"Scraps of the gate chain still hang from its wrists. The ledges above are littered with broken stone."',
            "environment_smash": '0',
            "wander": '0',
        },
        ('roguehamlet.dmm', 83, 39, 1): {
            "name": '"The Salt Cantor"',
            "desc": '"Brine pours from the gills of this drowned cantor. A cold light builds in its mouth."',
            "environment_smash": '0',
            "wander": '0',
            "maxHealth": '420',
            "health": '420',
        },
        ('roguehamlet.dmm', 117, 181, 5): {
            "name": '"The Kiln Keeper"',
            "desc": '"A towering kiln of living stone. Its feet have cracked the tiles around the altar."',
            "environment_smash": '0',
            "wander": '0',
        },
        ('smallforest.dmm', 25, 56, 1): {
            "name": '"Siltback"',
            "desc": '"An old punt lies split across its back. Fresh skin grows around each splinter."',
            "environment_smash": '0',
            "wander": '0',
        },
        ('smallforest.dmm', 50, 57, 2): {
            "name": '"Old Honeyjaw"',
            "desc": '"A black muzzle crusted in amber and the brass tags of long missing hounds."',
            "environment_smash": '0',
            "wander": '0',
        },
        ('smallforest.dmm', 93, 77, 1): {
            "name": '"The Husher"',
            "desc": '"The bells have fallen silent. In their place, a hundred mouths whisper under the stone."',
            "environment_smash": '0',
            "wander": '0',
        },
    }
    for source, z, roster in (
        ("roguehamlet.dmm", 2, (
            # Village
            (human + "orc/npc/marauder", [(100, 112), (106, 99)]),
            (human + "orc/npc/berserker", [(115, 111)]),
            (human + "orc/npc/warlord", [(106, 104)]),
            (human + "goblin/npc/ambush/cave", [(98, 120), (116, 101)]),
        )),
        ("roguehamlet.dmm", 1, (
            # West
            (human + "goblin/npc/ambush/cave", [(15, 102), (21, 109), (11, 118), (16, 127)]),
            (human + "orc/npc/marauder", [(20, 124)]),
            # Sea
            (human + "goblin/npc/ambush/sea", [(87, 39), (92, 44), (98, 33), (95, 39), (88, 30)]),
            # Crypt
            (human + "skeleton/npc/rockhill", [(104, 107), (111, 118)]),
            (human + "skeleton/npc/bogguard/master", [(115, 108)]),
            (animal + "rogue/skeleton/bow", [(117, 114), (103, 116)]),
            (animal + "rogue/haunt", [(110, 112)]),
            ("/obj/structure/bonepile", [(117, 103)]),
            # Hive
            (animal + "rogue/mirespider_lurker", [(117, 178)]),
            (animal + "rogue/mirespider_paralytic", [(121, 170), (104, 155)]),
            (animal + "retaliate/rogue/mirespider", [(119, 182), (116, 171)]),
        )),
        ("smallforest.dmm", 1, (
            # Bridge
            (human + "goblin/npc/ambush/cave", [(19, 85), (29, 85), (27, 72)]),
            (human + "orc/npc/footsoldier", [(31, 75)]),
            # Green
            (human + "skeleton/npc/bogguard", [(110, 65), (120, 60)]),
            (human + "skeleton/npc/bogguard/master", [(117, 54)]),
            (animal + "rogue/skeleton/bow", [(111, 54)]),
            (animal + "rogue/haunt", [(100, 62)]),
            # Church
            (human + "skeleton/npc/rockhill", [(24, 116), (36, 117)]),
            (animal + "rogue/skeleton/bow", [(36, 102), (22, 98)]),
            (animal + "rogue/haunt", [(26, 120)]),
            ("/obj/structure/bonepile", [(37, 112)]),
            # Drow
            (human + "elf/dark/drowraider/scourge", [(118, 90)]),
            (human + "elf/dark/drowraider/ambush", [(119, 76), (114, 86), (122, 77)]),
            # Tower
            (animal + "rogue/haunt/omen", [(75, 10)]),
            (animal + "rogue/skeleton/bow", [(76, 14)]),
            (human + "skeleton/npc/cultist", [(77, 16)]),
            ("/obj/structure/bonepile", [(71, 11)]),
            # Mine
            (human + "skeleton/npc/miner", [(27, 37), (32, 37)]),
            (human + "skeleton/npc/hard", [(28, 35)]),
            # Web
            (animal + "rogue/mirespider_lurker", [(35, 23)]),
            (animal + "rogue/mirespider_paralytic", [(33, 21)]),
            (animal + "retaliate/rogue/mirespider", [(37, 24), (36, 21), (33, 24)]),
            (animal + "retaliate/rogue/spider/rock", [(39, 23), (31, 23)]),
            # Wet
            (animal + "rogue/haunt", [(11, 57)]),
            (human + "skeleton/npc/pirate", [(16, 58), (12, 62)]),
        )),
        # Guardians of the outlying caches. Coordinates are local to each DMM.
        ("roguehamlet.dmm", 1, (
            (animal + "retaliate/bat", [(17, 42), (19, 102), (21, 81), (24, 83), (24, 109)]),
            (animal + "retaliate/rogue/bigrat", [(44, 116), (56, 105), (58, 105), (62, 103), (70, 125), (73, 126), (76, 107), (85, 107)]),
            (animal + "retaliate/rogue/mirespider", [(108, 161)]),
            (animal + "retaliate/rogue/spider/rock", [(11, 51), (14, 43), (26, 86), (101, 169), (109, 167)]),
            (animal + "retaliate/rogue/troll/cave", [(18, 126)]),
            (animal + "rogue/deepone", [(90, 43), (97, 42)]),
            (animal + "rogue/deepone/arm", [(88, 34)]),
            (animal + "rogue/deepone/spit", [(91, 47)]),
            (animal + "rogue/deepone/wiz/boss", [(83, 39)]),
            (animal + "rogue/haunt", [(116, 124)]),
            (animal + "rogue/mirespider_lurker", [(113, 159)]),
            (animal + "rogue/skeleton/bow", [(111, 114)]),
            (animal + "rogue/skeleton/spear", [(107, 103)]),
            (human + "goblin/npc/ambush/cave", [(13, 117), (15, 97), (18, 56)]),
            (human + "goblin/npc/cave", [(13, 54), (13, 99), (13, 114), (14, 119), (15, 57), (16, 99)]),
            (human + "goblin/npc/large/cave", [(15, 122)]),
            (human + "goblin/npc/sea", [(94, 35), (98, 39)]),
            (human + "skeleton/npc/bogguard", [(113, 113)]),
            (human + "skeleton/npc/cultist", [(107, 117), (109, 122)]),
            (human + "skeleton/npc/easy", [(113, 123)]),
            (human + "skeleton/npc/hard", [(113, 100)]),
            (human + "skeleton/npc/medium", [(112, 107)]),
            (human + "skeleton/npc/pirate", [(88, 32), (94, 26), (99, 23)]),
        )),
        ("roguehamlet.dmm", 2, (
            (animal + "retaliate/rogue/wolf", [(117, 98), (118, 100)]),
            (human + "goblin/npc/ambush/cave", [(101, 128), (108, 122)]),
            (human + "goblin/npc/cave", [(100, 131), (102, 101), (103, 104), (108, 127)]),
            (human + "orc/npc/berserker", [(115, 107)]),
            (human + "orc/npc/footsoldier", [(108, 130), (109, 119), (117, 108)]),
        )),
        ("roguehamlet.dmm", 4, (
            (animal + "retaliate/rogue/headless", [(118, 182)]),
            (animal + "retaliate/rogue/wolf", [(12, 36), (13, 32), (31, 28), (34, 29)]),
            (animal + "rogue/haunt", [(116, 183)]),
            (animal + "rogue/skeleton/spear", [(113, 180)]),
        )),
        ("roguehamlet.dmm", 5, (
            (animal + "retaliate/rogue/elemental/colossus", [(117, 181)]),
            (animal + "retaliate/rogue/headless", [(113, 181), (115, 178)]),
        )),
        ("smallforest.dmm", 1, (
            (animal + "retaliate/bat", [(50, 86), (52, 92), (54, 95)]),
            (animal + "retaliate/rogue/mirespider", [(23, 54), (23, 56)]),
            (animal + "retaliate/rogue/spider", [(32, 22), (38, 23)]),
            (animal + "retaliate/rogue/spider/rock", [(50, 89)]),
            (animal + "retaliate/rogue/troll/bog", [(25, 56)]),
            (animal + "retaliate/rogue/wolf_undead", [(20, 108), (20, 116)]),
            (animal + "rogue/dreamfiend/ancient/unbound", [(93, 77)]),
            (animal + "rogue/dreamfiend/unbound", [(70, 16), (76, 12), (90, 76), (94, 79), (94, 81)]),
            (animal + "rogue/haunt", [(15, 59), (25, 96)]),
            (animal + "rogue/skeleton/bow", [(40, 102)]),
            (animal + "rogue/skeleton/spear", [(40, 99), (120, 63)]),
            (human + "elf/dark/drowraider", [(113, 92), (119, 82), (121, 89)]),
            (human + "elf/dark/drowraider/ambush", [(107, 78), (122, 82)]),
            (human + "goblin/npc/ambush/cave", [(14, 84), (45, 32)]),
            (human + "goblin/npc/cave", [(12, 74), (12, 78), (26, 79), (40, 32), (44, 32)]),
            (human + "goblin/npc/large/cave", [(30, 79), (41, 34)]),
            (human + "skeleton/npc/bogguard", [(104, 54)]),
            (human + "skeleton/npc/cultist", [(34, 124), (41, 105), (65, 12), (101, 55)]),
            (human + "skeleton/npc/easy", [(30, 98), (113, 66), (115, 62)]),
            (human + "skeleton/npc/hard", [(33, 120)]),
            (human + "skeleton/npc/medium", [(25, 104), (32, 107), (122, 59)]),
            (human + "skeleton/npc/miner", [(28, 40), (32, 35)]),
            (human + "skeleton/npc/pirate", [(13, 59), (14, 59)]),
        )),
        ("smallforest.dmm", 2, (
            (animal + "retaliate/rogue/direbear", [(50, 57)]),
            (animal + "retaliate/rogue/spider", [(6, 18), (93, 5), (94, 8)]),
            (animal + "retaliate/rogue/spider/rock", [(24, 99), (25, 93), (96, 8)]),
            (animal + "retaliate/rogue/wolf", [(20, 106), (22, 112)]),
            (human + "goblin/npc/ambush/cave", [(54, 44)]),
            (human + "goblin/npc/cave", [(56, 44), (74, 5)]),
        )),
    ):
        for kind, positions in roster:
            for x, y in positions:
                variables = boss_overrides.get((source, x, y, z), {})
                if source == "smallforest.dmm" and (x, y) == (35, 23):
                    variables = {
                        "name": '"The Silk Widow"',
                        "desc": '"A great mire spider crowned with scraps of a drowned wedding veil. Smaller spiders cling to her shadow."',
                        "maxHealth": '390',
                        "health": '390',
                    }
                if source == "smallforest.dmm" and (x, y) == (75, 10):
                    variables = {
                        "name": '"The Last Astronomer"',
                        "desc": '"An empty robe turns to follow the stars reflected in the pool."',
                    }
                encounters[source, x, y, z, "npc", kind, json.dumps(variables, sort_keys=True)] += 1
    if encounters - after:
        failures.append(f"Missing encounters: {encounters - after}")
    deltas = []
    for action, changes in [("missing", before - after), ("new", after - before)]:
        for row in sorted(changes.elements()):
            deltas.append({"change": action, **dict(zip(fields, row))})
            if moves[action][row]:
                moves[action][row] -= 1
                continue
            if action == "new" and encounters[row]:
                encounters[row] -= 1
                continue
            if row[4] in ("start", "landmark", "portal", "npc"):
                failures.append(f"Review {action} spawn or route {row}")
    for action, remaining in moves.items():
        if +remaining:
            failures.append(f"Expected spawn moves ({action}): {+remaining}")
    output(out / "changes.csv", ["change", *fields], deltas)
    return failures


def validate_worlds(before: Path, after: Path) -> list[str]:
    """Compare two dedicated test worlds. Ignore unordered lists and random loot.

    Compare the actual key IDs and key counts, not generated per-world hashes.
    Absolute z offsets can change when auxiliary levels are packed differently.
    """
    failures = []
    summaries = []
    for is_after, path in enumerate((before, after)):
        log = {}
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            if line.strip():
                row = json.loads(line)
                log.setdefault(row["kind"], []).append(row)
        required = {"start", "override", "job", "role", "wave", "class", "queue", "clock",
                    "equip", "member", "group", "late", "latejob", "resident", "seat", "hall", "portal", "quest"}
        missing = required - set(log)
        if missing:
            return [f"{path} incomplete probe, missing {sorted(missing)}"]
        signatures = {}
        for kind in ("job", "role", "wave", "class", "clock", "queue"):
            signatures[kind] = Counter(json.dumps(r, sort_keys=True) for r in log[kind])
        signatures["markers"] = Counter((r["type"], r["name"], r["delete"], tuple(r["override"]))
                                        for r in log["start"])
        signatures["access"] = Counter((r["type"], r["from"], r["to"], r["watch"], r["trait"],
                                         r["owner"], r["outsider"], r["targets"]) for r in log["portal"])
        signatures["quests"] = Counter((r["type"], r["region"], tuple(r["types"])) for r in log["quest"])
        signatures["equipment"] = Counter(
            (r["job"], r["class"], r["feminine"], r["outfit"], r["suboutfit"], tuple(sorted(r["keys"])),
             sum(i.startswith("/obj/item/roguekey/") for i in r["gear"])) for r in log["equip"])
        signatures["members"] = Counter((r["wave"], r["role"], r["antag"], tuple(sorted(r["keys"])))
                                         for r in log["member"])
        summaries.append(signatures)

        def check(ok, message):
            if not ok:
                failures.append(f"{path} {message}")

        # New Player is an incorporeal lobby mob on CentCom, intentionally in void.
        for marker in log["start"] + log["late"]:
            if marker["type"] != START + "new_player":
                check(not marker["issues"], f"obstructed {marker}")
        overrides = {}
        for r in log["override"]:
            overrides.setdefault(r["title"], set()).add(tuple(r["pos"]))
        seats = {tuple(r["pos"]) for r in log["seat"]}
        check(len(seats) == len(log["seat"]) == 50, "stacked arrivals")
        for job in ("Adventurer", "Refugee", "Migrant", "Pilgrim", "Skeleton"):
            check(seats == overrides.get(job), f"wrong hall override for {job}")
        check(seats == {tuple(r["start"]) for r in log["hall"]}, "missing hall walk")
        for walk in log["hall"]:
            check(all(walk[k] for k in ("out", "back", "access", "targets")), f"hall walk {walk}")
        for road in log["portal"]:
            check(road["moved"] == road["targets"] and road["targets"] and road["owner"]
                  and not (road["trait"] and road["outsider"]), f"route access {road}")
        for point in log["quest"]:
            check(point["same_area"] and not point["issues"], f"quest landing {point}")
        active = {r["type"] for r in log["job"] if r["spawn"] or r["total"]}
        check(active == {r["job"] for r in log["equip"]}, "equipment coverage")
        check(active == {r["job"] for r in log["latejob"]}, "late entry coverage")
        late = {tuple(r["pos"]) for r in log["late"]}
        check(len(late) == 8, "common late entry pool")
        for join in log["latejob"]:
            check(tuple(join["dest"]) in overrides.get(join["title"], late), f"wrong late entry {join}")
        starts = {}
        for r in log["start"]:
            starts.setdefault(r["name"], set()).add(tuple(r["pos"]))
        for row in log["equip"]:
            pool = overrides.get(row["title"]) or starts.get(row["title"]) or late
            check(tuple(row["start"]) in pool, f"invalid initial position for {row['title']}")
        for resident in log["resident"]:
            check(resident["ok"] and resident["check"] and tuple(resident["late"]) in late,
                  f"resident placement {resident}")
        check(Counter(r["type"] for r in log["wave"]) == Counter(r["wave"] for r in log["group"]),
              "missing waves")
        check(len(log["member"]) == sum(w["max"] for w in log["wave"]), "missing group members")
        for r in log["member"]:
            check(not r["antag"] or r["is_antag"], f"antagonist not granted for {r['role']}")
        if is_after:
            for group in log["group"]:
                check(group["slots"] == group["unique"] == group["actors"] and not group["issues"],
                      f"stacked wave {group}")
            for wave in log["wave"]:
                spots = [r["safe"] for r in log["override"] if r["title"] == wave["spawn_landmark"]]
                check(spots and min(spots) >= wave["max"], f"insufficient group capacity {wave['type']}")
            claims = {r["id"] for r in log.get("claim", [])}
            check({"house2", "house4"} <= claims, "missing resident claim")
            for claim in log.get("claim", []):
                check(not claim["stranger"] and claim["owner"] and claim["matching"] == 2
                      and claim["matched"] and not claim["repeated"], f"bad home keys {claim}")
        print(f"  {path}: {len(log['start'])} starts, {len(active)} active jobs, "
              f"{len(log['equip'])} loadouts, {len(log['wave'])} waves, {len(log['member'])} members")
    for category, expected in summaries[0].items():
        observed = summaries[1][category]
        if expected != observed:
            failures.append(f"Worlds differ for {category}, missing {expected - observed}, new {observed - expected}")
    return failures



def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", default=BASE)
    parser.add_argument("--out", type=Path, default=Path("tmp/production/spawns"))
    parser.add_argument("--worlds", nargs=2, type=Path, metavar=("BEFORE", "AFTER"),
                        help="also compare spawntest.jsonl files from the isolated server runs")
    args = parser.parse_args()
    base = git("rev-parse", "--verify", f"{args.baseline}^{{commit}}").decode().strip()
    # The production pass owns only the town and the forest. A spawn-only
    # comparison would miss furniture or wall edits in shared locations.
    for name in ("advspawnhamlet", "banditmountain", "vl_manor", "lichlair", "wretchfort"):
        for suffix in ("dmm", "json"):
            path = f"_maps/map_files/otherz/{name}.{suffix}"
            if git("hash-object", path).strip() != git("rev-parse", f"{base}:{path}").strip():
                raise SystemExit(f"Outside Hamlet town/forest scope: {path}")
    print("Baseline", base)
    pre = snapshot(base, args.out / "pre")
    print("Worktree")
    post = snapshot(None, args.out / "post")
    failures = compare(pre, post, args.out)
    if args.worlds:
        failures.extend(validate_worlds(*args.worlds))
    if failures:
        raise SystemExit("\n".join(failures))
    print("OK spawn identities, reviewed positions, map configuration and spawn rules")


if __name__ == "__main__":
    main()
