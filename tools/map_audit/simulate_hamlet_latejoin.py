#!/usr/bin/env python3
"""Sensitivity of service coverage to voluntary latejoin choices in Hamlet."""

import argparse
from collections import Counter
import csv
from pathlib import Path
import random

from simulate_hamlet_slots import ESSENTIAL, assign, limits, read_server, voters


def vacancies(seats):
    return [roles for roles in ESSENTIAL.values() if not any(seats[k] for k in roles)]


def arrive(seats, arrivals, draws, takeup, caps, steps):
    """Offer jobs only from an arrival's three preferences, in order."""
    seats = seats.copy()
    shifts = joined = 0
    for picks, draw in zip(arrivals, draws):
        cap = limits(caps, steps, sum(seats.values()))
        available = [k for k in picks if seats[k] < cap[k]]
        if not available:
            continue
        job = available[0]
        if draw < takeup:
            marked = {k for group in vacancies(seats) for k in group}
            job = next((k for k in available if k in marked), job)
        shifts += job != available[0]
        seats[job] += 1
        joined += 1
    empty = len(vacancies(seats))
    return Counter(joined=joined, changed=shifts, empty=empty, all_staffed=int(not empty))


def simulate(caps, steps, rounds, seed):
    rng = random.Random(seed)
    for n in (40, 45, 50):
        for scenario in ("uniform", "military", "scarce"):
            results = {rate: Counter() for rate in (0, 0.5, 1)}
            for _ in range(rounds):
                ready = voters(rng, n - 5, scenario)
                _, seats = assign(ready, limits(caps, steps, len(ready)))
                arrivals = voters(rng, 5, scenario)
                draws = [rng.random() for _ in arrivals]
                for rate, total in results.items():
                    total.update(arrive(seats, arrivals, draws, rate, caps, steps))
            for rate, total in results.items():
                yield dict(applicants=n, ready=n-5, scenario=scenario, takeup=rate, rounds=rounds,
                           seed=seed, **{k: round(v / rounds, 5) for k, v in total.items()})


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
    rows = list(simulate(*read_server(args.jobs, args.slots_log), args.rounds, args.seed))
    with args.output.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=rows[0])
        writer.writeheader()
        writer.writerows(rows)
