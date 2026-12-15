"""What if players voluntarily reconsider a backup after seeing Hamlet lobby hints?"""
import argparse
from collections import Counter
import csv
from pathlib import Path
import random

from simulate_hamlet_backups import SERVICE, ballots, distribute, town_jobs
from simulate_hamlet_slots import ESSENTIAL, limits, read_server


def respond(rows, volunteers, rank, high, allow_new):
    """Model sequential voters reopening the menu with all applicants ready."""
    result = rows.copy()
    medium = {SERVICE.get(job) for _, picks, _ in rows for job in picks}
    changed = added = 0
    for i, groups in volunteers:
        first, mid, low = rows[i]
        options = [job for job, group in SERVICE.items()
                   if job != "merchant" and group not in high and job not in mid
                   and (allow_new or job in low)]
        if not options:
            continue
        # A double star takes precedence. Split remaining ties independently
        # of the shared job shuffle used by the assignment controller.
        choice = min(options, key=lambda job: (SERVICE[job] in medium, job not in low, groups[job]))
        medium.add(SERVICE[choice])
        result[i] = first, sorted(mid + [choice], key=rank.get), [j for j in low if j != choice]
        changed += 1
        added += choice not in low
    return result, changed, added


def fixed(assigned):
    return {i: pair for i, pair in assigned.items() if not pair[1] or pair[0] in ("lord", "merchant")}


def simulate(caps, steps, rounds, seed):
    rng = random.Random(seed)
    response = random.Random(seed + 1)
    _, town = town_jobs(steps)
    for n in (40, 45, 50):
        cap = limits(caps, steps, n)
        for scenario in ("uniform", "military", "scarce"):
            totals = {mode: Counter() for mode in ("unchanged", "promote", "volunteer")}
            for _ in range(rounds):
                rank = {}
                rows = ballots(rng, n, scenario, rank)
                votes = Counter(row[0][0] for row in rows)
                high = {SERVICE.get(job) for job in votes}
                contested = [i for i, (first, _, _) in enumerate(rows)
                             if first[0] in steps and votes[first[0]] > cap[first[0]]]
                response.shuffle(contested)
                volunteers = [(i, {job: response.random() for job in SERVICE})
                              for i in contested if response.random() < 0.2]
                for mode, total in totals.items():
                    if mode == "unchanged":
                        updated, changed, added = rows, 0, 0
                    else:
                        updated, changed, added = respond(rows, volunteers, rank, high, mode == "volunteer")
                    assigned, stats = distribute(updated, cap, town, True, diversify=True)
                    if mode == "unchanged":
                        locked = fixed(assigned)
                        # No free candidate after required and first assignments
                        # vs. at least one volunteer who went to another job.
                        remaining = {job for i, row in enumerate(rows) if i not in locked
                                     for tier in row[1:] for job in tier}
                        for group, jobs in ESSENTIAL.items():
                            stats["blocked_" + group] = int(stats["empty_" + group]
                                                            and remaining.isdisjoint(jobs))
                    assert fixed(assigned) == locked
                    assert all(job in updated[i][tier] for i, (job, tier) in assigned.items())
                    stats.update(contested=len(contested), changed=changed, added=added)
                    total.update(stats)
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
    args = parser.parse_args()
    if args.rounds < 1:
        parser.error("--rounds must be positive")
    data = list(simulate(*read_server(args.jobs, args.slots_log), args.rounds, args.seed))
    with args.output.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=data[0])
        writer.writeheader()
        writer.writerows(data)
