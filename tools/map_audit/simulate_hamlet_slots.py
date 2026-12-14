#!/usr/bin/env python3
"""Compare Hamlet job limits under identical, synthetic preference lists.

Inputs are a Hamlet server's jobs.jsonl and hamlet_slots_test.dm log. Each
synthetic voter is eligible for all their picks and lists one job per tier.
The output measures preference assignment before fallback or lobby rejection.
It does not estimate player demand, equipment proficiency or job performance.
"""
import argparse
from collections import Counter
import csv
import json
from pathlib import Path
import random
import re

# Categories for counting seats, not changes to in-game departments.
GROUPS = {
    "garrison": "guardsman manorguard warden vanguard knight squire rookie sergeant veteran wardenmaster watchcaptain captain marshal dungeoneer",
    "food": "farmer cook barkeep knavewench",
    "care": "physician apothecary",
    "craft": "guildmaster guildsman gapprentice tailor",
    "market": "merchant shophand steward clerk",
    "temple": "monk priest templar martyr keeper churchling druid orthodoxist absolver puritan",
    "court": "lord hand prince chaplain councillor butler servant jester wapprentice magician",
    "other": "adventurer mercenary villager orphan nightmaiden niteman archivist crier",
}
POOLS = {k: v.split() for k, v in GROUPS.items()}
ROLES = [role for roles in POOLS.values() for role in roles]
ESSENTIAL = {
    "medicine": ["physician", "apothecary"],
    "farming": ["farmer"],
    "kitchen": ["cook", "barkeep", "knavewench"],
    "guild": ["guildmaster", "guildsman"],
    "trade": ["merchant", "shophand"],
    "watch": ["guardsman", "sergeant", "watchcaptain"],
    "temple": ["priest", "monk", "keeper"],
}
GARRISON = {"guardsman", "manorguard", "warden", "vanguard", "knight", "squire"}
CONFIG = "_maps/map_files/roguetown/otherz/map_adjustment_roguehamlet.dm"


def parse_steps(data):
    return {role: json.loads("[" + values + "]") for role, values in
            re.findall(r"/datum/job/roguetown/(\w+) = list\(([0-9, ]+)\)", data)}


def read_server(capture, log):
    caps = {}
    for line in capture.read_bytes().splitlines():
        path, _, _, cap = json.loads(line)
        if path.count("/") == 4:
            caps[path.rsplit("/", 1)[-1]] = cap
    steps = {}
    for line in log.read_text(errors="replace").splitlines():
        match = re.fullmatch(r"SLOTS /datum/job/roguetown/(\w+) (\d+) (\d+) (\[.*\])", line)
        if match:
            name, spawn, total, thresholds = match.groups()
            steps[name] = json.loads(thresholds)
            if not (int(spawn) == int(total) == caps[name] == len(steps[name]) + 1):
                raise ValueError(f"Inconsistent job {name}")
    if len(steps) != 19 or any(caps.get(k, 0) <= 0 for k in ROLES):
        raise ValueError("Expected the Hamlet roster and 19 scaled roles")
    return caps, steps


def limits(caps, steps, n):
    result = {k: caps[k] for k in ROLES}
    for k, thresholds in steps.items():
        result[k] = min(caps[k], 1 + sum(n >= t for t in thresholds))
    # Both jobs have their own population policy, even in static mode.
    result["adventurer"] = max(4, min(10, n // 10))
    result["mercenary"] = max(2, min(5, n // 20))
    return result


def voters(rng, n, scenario):
    # First choices: equal by title, or 55% directed to the six scaled
    # military roles, or quarter-weight for medical/guild roles on all tiers.
    scarce = set(POOLS["care"] + POOLS["craft"])
    pool = [k for k in ROLES for _ in range(1 if scenario == "scarce" and k in scarce else 4)]
    result = []
    for _ in range(n):
        picks = []
        if scenario == "military" and rng.random() < 0.55:
            picks.append(rng.choice(sorted(GARRISON)))
        while len(picks) < 3:
            k = rng.choice(pool)
            if k not in picks:
                picks.append(k)
        result.append(picks)
    rng.shuffle(result)
    return result


def assign(ballots, cap):
    # do_required_jobs selects one willing candidate before standard passes.
    chosen = {}
    seats = Counter()
    for role in ("lord", "merchant"):
        candidates = ((choices.index(role), i) for i, choices in enumerate(ballots)
                      if role in choices and i not in chosen)
        if candidate := min(candidates, default=None):
            rank, i = candidate
            chosen[i] = rank
            seats[role] += 1
    for rank in range(3):
        for i, choices in enumerate(ballots):
            if i in chosen:
                continue
            k = choices[rank]
            if seats[k] < cap[k]:
                seats[k] += 1
                chosen[i] = rank
    return chosen, seats


def allocate(ballots, cap):
    chosen, seats = assign(ballots, cap)
    result = Counter(first=sum(rank == 0 for rank in chosen.values()),
                     no_pick=len(ballots) - len(chosen), titles=len(seats))
    result.update({k: sum(seats[r] for r in names) for k, names in POOLS.items()})
    result.update({"empty_" + k: int(not any(seats[r] for r in names)) for k, names in ESSENTIAL.items()})
    result["empty"] = sum(result["empty_" + k] for k in ESSENTIAL)
    result["all_staffed"] = int(result["empty"] == 0)
    # A missing service can reflect demand even when the role has open seats.
    # An unlisted service cannot be filled from these ballots before fallback.
    listed = {role for choices in ballots for role in choices}
    result.update({"unlisted_" + k: int(listed.isdisjoint(names)) for k, names in ESSENTIAL.items()})
    result["scaled_guard"] = sum(seats[r] for r in GARRISON)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("jobs", type=Path)
    parser.add_argument("slots_log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=1000)
    parser.add_argument("--seed", type=int, default=514)
    parser.add_argument("--candidate", type=Path, default=Path(CONFIG))
    args = parser.parse_args()
    if args.rounds < 1:
        parser.error("--rounds must be positive")
    caps, before = read_server(args.jobs, args.slots_log)
    candidate = parse_steps(args.candidate.read_text(encoding="utf-8-sig"))
    if before.keys() != candidate.keys():
        raise ValueError("Different role lists")
    for role, thresholds in candidate.items():
        if len(thresholds) + 1 != caps[role] or sorted(set(thresholds)) != thresholds:
            raise ValueError(f"Bad thresholds for {role}")
    policies = {"static": {}, "baseline": before, "candidate": candidate}
    rng = random.Random(args.seed)
    rows = []
    for n in (40, 45, 50):
        for scenario in ("uniform", "military", "scarce"):
            choices = [voters(rng, n, scenario) for _ in range(args.rounds)]
            for policy, steps in policies.items():
                cap = limits(caps, steps, n)
                agg = Counter()
                for ballots in choices:
                    agg.update(allocate(ballots, cap))
                rows.append(dict(players=n, scenario=scenario, policy=policy,
                                 rounds=args.rounds, seed=args.seed,
                                 guard_limit=sum(cap[k] for k in GARRISON),
                                 dynamic_limit=sum(cap[k] for k in before),
                                 **{k: round(v / args.rounds, 5) for k, v in agg.items()}))
    with args.output.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=rows[0])
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    main()
