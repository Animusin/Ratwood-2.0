"""Paired roundstart comparison for multiple picks per preference tier."""
import argparse
from collections import Counter
import csv
import json
from pathlib import Path
import random

from simulate_hamlet_slots import ESSENTIAL, GARRISON, POOLS, ROLES, limits, read_server


SERVICE = {job: group for group, jobs in ESSENTIAL.items() for job in jobs}


def ballots(rng, count, scenario):
    """High, two medium, two low. Use the same shuffled job order for all voters."""
    rare = set(POOLS["care"] + POOLS["craft"])
    pool = [job for job in ROLES for _ in range(1 if scenario == "scarce" and job in rare else 4)]
    order = rng.sample(ROLES, len(ROLES))
    rank = {job: i for i, job in enumerate(order)}
    choices = []
    for _ in range(count):
        picks = []
        if scenario == "military" and rng.random() < 0.55:
            picks.append(rng.choice(sorted(GARRISON)))
        while len(picks) < 5:
            job = rng.choice(pool)
            if job not in picks:
                picks.append(job)
        choices.append((picks[:1], sorted(picks[1:3], key=rank.get), sorted(picks[3:], key=rank.get)))
    rng.shuffle(choices)
    return choices


def distribute(choices, caps, town, prefer):
    assigned = {}
    seats = Counter()
    covered = set()

    def take(i, job, tier):
        assigned[i] = (job, tier)
        seats[job] += 1
        if job in SERVICE:
            covered.add(SERVICE[job])

    for job in ("lord", "merchant"):
        candidate = next(((i, t) for t in range(3) for i, row in enumerate(choices)
                          if i not in assigned and job in row[t]), None)
        if candidate:
            take(candidate[0], job, candidate[1])
    for tier in range(3):
        for i, row in enumerate(choices):
            if i in assigned:
                continue
            picks = row[tier]
            if prefer and tier and town.issuperset(picks):
                picks = sorted(picks, key=lambda job: job not in SERVICE or SERVICE[job] in covered)
            for job in picks:
                if seats[job] < caps[job]:
                    take(i, job, tier)
                    break
    assert all(v <= caps[job] for job, v in seats.items())
    result = Counter(first=sum(t == 0 for job, t in assigned.values()), no_pick=len(choices)-len(assigned),
                     distinct=len(seats), staffed=int(len(covered) == len(ESSENTIAL)),
                     empty=len(ESSENTIAL)-len(covered), scaled_guard=sum(seats[j] for j in GARRISON))
    result.update({"empty_" + group: int(group not in covered) for group in ESSENTIAL})
    return assigned, result


def compare(caps, steps, rounds, seed, replay=None):
    rng = random.Random(seed)
    town = (set(steps) | SERVICE.keys()) - {"merchant"}
    for n in (40, 45, 50):
        cap = limits(caps, steps, n)
        for scenario in ("uniform", "military", "scarce"):
            totals = [Counter(), Counter()]
            for iteration in range(rounds):
                choices = ballots(rng, n, scenario)
                original, before = distribute(choices, cap, town, False)
                updated, after = distribute(choices, cap, town, True)
                if replay is not None and iteration < 10:
                    replay.setdefault(n, []).append(dict(scenario=scenario, ballots=choices,
                                                         expected=[updated.get(i, (None,))[0] for i in range(n)]))

                def fixed(pair):
                    return pair[1] == 0 or pair[0] in ("lord", "merchant")
                assert {i: x for i, x in original.items() if fixed(x)} == {
                    i: x for i, x in updated.items() if fixed(x)}
                totals[0].update(before)
                totals[1].update(after)
            for policy, results in zip(("shuffle", "service"), totals):
                yield dict(players=n, scenario=scenario, policy=policy, rounds=rounds, seed=seed,
                           **{key: round(value/rounds, 6) for key, value in results.items()})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("jobs", type=Path)
    parser.add_argument("slots_log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=1000)
    parser.add_argument("--seed", type=int, default=514)
    parser.add_argument("--replay", type=Path, help="Export up to ten rounds per scenario for hamlet_slots_test.dm")
    args = parser.parse_args()
    if args.rounds < 1:
        parser.error("--rounds must be positive")
    replay = {} if args.replay else None
    rows = list(compare(*read_server(args.jobs, args.slots_log), args.rounds, args.seed, replay))
    if args.replay:
        with args.replay.open("x", encoding="utf-8") as handle:
            json.dump(replay, handle, separators=(",", ":"))
    with args.output.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=rows[0])
        writer.writeheader()
        writer.writerows(rows)
