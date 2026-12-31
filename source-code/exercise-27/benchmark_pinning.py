"""Compare thread binding policies within identical Linux CPU allocations."""

import argparse
import csv
import os
import random
import sys
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "exercise-12"))
from benchmark_auto import read_field, root, run, solve


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cpus", type=int, nargs="+", required=True,
                        help="one available logical CPU per physical core")
    parser.add_argument("--repeats", type=int, default=10)
    parser.add_argument("--csv", type=Path, help="save individual measurements")
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    cpus = args.cpus
    if len(cpus) < 2 or len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
        parser.error("Choose at least two distinct available CPU IDs")
    name = "ex27_solution"
    if not (root / "build" / "release" / "bin" / name).is_file():
        parser.error("Build release target ex27_solution first")
    counts = sorted({min(n, len(cpus)) for n in (2, 4, len(cpus))})
    check = (513, 385, 1e-6, 7)
    reference = solve(*check)
    with TemporaryDirectory() as work:
        path = Path(work) / "check.txt"
        for threads in counts:
            for pin in (False, True):
                run((name, threads), cpus, check, path, 1e-12, pin=pin)
                time, field = read_field(path)
                np.testing.assert_allclose(time, check[2] * check[3], rtol=1e-12, atol=0)
                np.testing.assert_allclose(field, reference, rtol=1e-10, atol=1e-12)

    rng = random.Random(27)
    rows = []
    for grid in [(1025, 1025, 1e-7, 240), (4097, 4097, 1e-8, 12)]:
        expected = None
        print(f"Grid {grid}, median [min, max] in ms")
        for threads in counts:
            samples = {False: [], True: []}
            for trial in range(args.repeats + 1):
                order = [False, True]
                rng.shuffle(order)
                for pin in order:
                    seconds, peak, rate = run((name, threads), cpus, grid, tolerance=1e-12, pin=pin)
                    if expected is None:
                        expected = peak, rate
                    np.testing.assert_allclose((peak, rate), expected, rtol=1e-10, atol=1e-12)
                    if trial:
                        samples[pin].append(seconds * 1000)
                        rows.append((*grid, threads, trial, "close" if pin else "false", seconds))
            for pin, values in samples.items():
                print(f"{threads} pinned={pin}: {median(values):.2f} [{min(values):.2f}, {max(values):.2f}]")
            wins = sum(p < u for p, u in zip(samples[True], samples[False]))
            print(f"Pinned faster in {wins}/{args.repeats} pairs")
    if args.csv:
        with args.csv.open("w", newline="") as stream:
            writer = csv.writer(stream, lineterminator="\n")
            writer.writerow(("nx", "ny", "dt", "steps", "threads", "round", "proc_bind", "seconds"))
            writer.writerows(rows)


if __name__ == "__main__":
    main()
