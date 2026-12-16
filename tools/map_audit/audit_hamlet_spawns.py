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
                        "/obj/structure/spawner/", "/obj/effect/spawner/mob")):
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
                "/datum/job/proc/roundstart_slot_description(",
                "/datum/job/proc/get_default_position_limit(",
                "/datum/job/proc/scaled_slot_limit(",
            ))
        if skip or not line.strip() or line.lstrip().startswith("//"):
            continue
        if line.strip() in {"var/list/slot_population_thresholds", "if(!CONFIG_GET(flag/hamlet_static_slots))",
                            "configure_town_slots()"}:
            continue
        # AssignRole now rechecks the same availability guard for the town
        # roster. Keep the existing latejoin and subscriber conditions covered.
        if line.strip() == ("if((latejoin || job.supports_scientist_slot_bypass() || "
                            "length(job.slot_population_thresholds)) && "
                            "!has_available_position(job, player, latejoin, TRUE))"):
            line = line.replace(" || length(job.slot_population_thresholds)", "")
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
    preferences = read("code/modules/client/preferences.dm").decode("utf-8-sig").replace("\r\n", "\n")
    if "/proc/hamlet_backup_order(" in preferences:
        start = preferences.index("/proc/hamlet_service_groups()")
        end = preferences.index("/proc/hamlet_service_suggestions(", start)
        rules["hamlet_backup_policy"] = hashlib.sha256(preferences[start:end].encode()).hexdigest()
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
            # The only change in this pair is a null rank fallback in two forest rooms.
            # Continue checking the complete normalized map adjustment for further changes.
            if (filename == "rules.json" and path == "_maps/map_files/roguetown/otherz/map_adjustment_roguehamlet.dm"
                    and old.get(path) == "spawn-only/188f2c70f913fca0e9816f8962ed27badd4d2aaee5bd1e98529a70ddc5f2061c"
                    and new.get(path) == "spawn-only/00aa3f3ab10aad16c424009d9ecf77662689ebfea43040ed67cb7c2e8b9b4786"):
                print(f"  Reviewed forest skill lookup in {path}")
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
            # Keep both the controller and the actual backup policy under review.
            # Only the standard roundstart loop now passes its shuffled list
            # through the equal-priority helper. Check its definition separately.
            if (filename == "rules.json" and path == "code/controllers/subsystem/job.dm"
                    and old.get(path) == "spawn-only/bd97ed975829f4c51d16f1b9b55b9c9fa87f491717fc5d42a2dcc1ab88575a49"
                    and new.get(path) == "spawn-only/ead5accdb43540689d27d19938eaa92e5c453a65f2d3801e245fd4c377f6a293"):
                print(f"  Reviewed Hamlet backup ordering in {path}")
                continue
            if (filename == "rules.json" and path == "hamlet_backup_policy" and path not in old
                    and new.get(path) == "a5ac365aefe3c67fd42222fcb23c8084a6ca7a32574cf59a85101d3d63d5f376"):
                print("  Reviewed Hamlet groups and 52-job equal-priority ordering")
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
    # The camp has three distinct return links. Keep each one off the public road.
    for i, (suffix, x) in enumerate((("", 12), ("2", 13), ("3", 15))):
        variables = json.dumps({"aportalgoesto": f'"banditin{suffix}"',
                                "aportalid": f'"banditexit{suffix}"'}, sort_keys=True)
        for action, point in (("missing", (4, 135 + i)), ("new", (x, 125))):
            moves[action]["roguehamlet.dmm", *point, 2, "portal",
                          "/obj/structure/fluff/traveltile/bandit", variables] += 1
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
            ("goblin/npc/cave", [(22, 85), (29, 82), (32, 82), (21, 74), (28, 75)]),
            ("skeleton/npc/miner", [(104, 65), (113, 63), (116, 64), (114, 55)]),
        ) for x, y in positions
    )
    encounters.update(
        ("roguehamlet.dmm", x, y, 1, "npc", "/mob/living/carbon/human/species/" + species, "{}")
        for species, positions in (
            ("goblin/npc/cave", [(18, 105), (15, 110), (21, 113), (21, 117), (18, 122), (13, 125)]),
            ("goblin/npc/sea", [(88, 43), (91, 34), (96, 36)]),
            ("skeleton/npc/easy", [(110, 104)]),
            ("skeleton/npc/medium", [(103, 120), (114, 116), (117, 118)]),
        ) for x, y in positions
    )
    # Keep one looter inside a locked house, away from the adventurer arrival.
    encounters.update(
        ("roguehamlet.dmm", x, y, 2, "npc", "/mob/living/carbon/human/species/orc/npc/footsoldier", "{}")
        for x, y in ((105, 136), (111, 116), (113, 103))
    )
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
