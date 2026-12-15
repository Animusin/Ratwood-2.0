"""Evaluate voluntary Medium links using the same roundstart ballots as the Hamlet demand report."""
import argparse
from collections import Counter
import csv
import json
from pathlib import Path
import random

from simulate_hamlet_backups import SERVICE, ballots, distribute, town_jobs
from simulate_hamlet_demand import fixed
from simulate_hamlet_slots import ESSENTIAL, limits, read_server


def offer(row, high, medium, offset):
    """The lobby has already filtered unavailable jobs. Assume all eligible here."""
    first, mid, low = row
    own = {SERVICE.get(job) for job in first + mid}
    best = -1
    options = []
    for group, jobs in ESSENTIAL.items():
        if group in high or group in own:
            continue
        candidates = [job for job in jobs if job != "merchant"]
        raised = [job for job in candidates if job in low]
        score = 2 * (group not in medium) + bool(raised)
        if score > best:
            options.clear()
            best = score
        if score == best:
            options.append(raised or candidates)
    if options:
        group = options[offset % len(options)]
        return group[(offset // len(options)) % len(group)]


def simulate(caps, steps, rounds, seed, replay):
    rng = random.Random(seed)
    response = random.Random(seed + 1)
    _, town = town_jobs(steps)
    for n in (40, 45, 50):
        cap = limits(caps, steps, n)
        for scenario in ("uniform", "military", "scarce"):
            totals = {mode: Counter() for mode in ("unchanged", "together", "sequential", "low_only")}
            for iteration in range(rounds):
                rank = {}
                rows = ballots(rng, n, scenario, rank)
                votes = Counter(row[0][0] for row in rows)
                high = {SERVICE.get(job) for job in votes}
                medium = {SERVICE.get(job) for _, picks, _ in rows for job in picks}
                # Lobby order, reopening order and assignment shuffle are independent.
                order = response.sample(range(n), n)
                volunteers = [i for i, (first, _, _) in enumerate(rows)
                              if first[0] in steps and votes[first[0]] > cap[first[0]]
                              and response.random() < 0.20]
                response.shuffle(volunteers)
                for mode, total in totals.items():
                    updated = rows.copy()
                    seen = medium.copy()
                    accepted = {}
                    checks = []
                    for i in volunteers if mode != "unchanged" else ():
                        choice = offer(rows[i], high, seen, order[i])
                        first, mid, low = rows[i]
                        if replay is not None and iteration < 10 and mode == "sequential":
                            checks.append([i + 1, order[i], choice])
                        if not choice or (mode == "low_only" and choice not in low):
                            continue
                        accepted[i] = choice
                        if mode != "together":
                            seen.add(SERVICE[choice])
                        updated[i] = first, sorted(mid + [choice], key=rank.get), [j for j in low if j != choice]
                    assigned, stats = distribute(updated, cap, town, True, diversify=True)
                    if mode == "unchanged":
                        locked = fixed(assigned)
                        baseline = stats["staffed"]
                    assert fixed(assigned) == locked
                    assert all(job in updated[i][tier] for i, (job, tier) in assigned.items())
                    stats.update(accepted=len(accepted), new=sum(j not in rows[i][2] for i, j in accepted.items()),
                                 received=sum(assigned.get(i) == (j, 1) for i, j in accepted.items()),
                                 gained=int(stats["staffed"] > baseline), lost=int(stats["staffed"] < baseline))
                    total.update(stats)
                    if replay is not None and iteration < 10 and mode == "sequential":
                        replay.setdefault(n, []).append(dict(scenario=scenario, ballots=updated,
                                                             original=rows, offers=checks,
                                                             expected=[assigned.get(i, (None,))[0] for i in range(n)]))
            for mode, total in totals.items():
                yield dict(players=n, scenario=scenario, mode=mode, rounds=rounds, seed=seed,
                           **{key: round(value / rounds, 6) for key, value in total.items()})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("jobs", type=Path)
    parser.add_argument("slots_log", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=1000)
    parser.add_argument("--seed", type=int, default=514)
    parser.add_argument("--replay", type=Path)
    args = parser.parse_args()
    if args.rounds < 1:
        parser.error("--rounds must be positive")
    replay = {} if args.replay else None
    data = list(simulate(*read_server(args.jobs, args.slots_log), args.rounds, args.seed, replay))
    if args.replay:
        with args.replay.open("x", encoding="utf-8") as handle:
            json.dump(replay, handle, separators=(",", ":"))
    with args.output.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=data[0])
        writer.writeheader()
        writer.writerows(data)
