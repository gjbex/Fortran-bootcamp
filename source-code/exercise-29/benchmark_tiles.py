"""Compare compile-time tile dimensions at one fixed OpenMP team size on Linux."""

import argparse
import csv
import math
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
    parser.add_argument("--cpus", required=True, type=int, nargs="+", help="one available CPU ID per core")
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--csv", type=Path, default=root / "build/ex29-tiles.csv")
    args = parser.parse_args()
    cpus = args.cpus
    if len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
        parser.error("Choose distinct available CPU IDs")
    if args.repeats < 1:
        parser.error("--repeats must be positive")

    names = ["ex27_solution"] + [f"ex29_{w}x{h}" for w in (32, 64, 128, 256) for h in (16, 32, 64, 128)]
    for name in names:
        if not (root / "build/release/bin" / name).is_file():
            parser.error("Build release targets ex27_solution and ex29_tiles first")
    check = (521, 269, 1e-6, 8)
    reference = solve(*check)
    with TemporaryDirectory() as work:
        path = Path(work) / "field.txt"
        for name in names:
            run((name, len(cpus)), cpus, check, path)
            time, field = read_field(path)
            np.testing.assert_allclose(time, check[2] * check[3], rtol=1e-12, atol=0)
            np.testing.assert_allclose(field, reference, rtol=1e-10, atol=1e-12)
    print("Field checks passed", flush=True)

    rng = random.Random(29)
    with args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["nx", "ny", "dt", "steps", "threads", "round", "program", "seconds"])
        for grid in [(1025, 1025, 1e-7, 60), (4097, 4097, 1e-8, 12)]:
            times = {name: [] for name in names}
            for trial in range(args.repeats + 1):
                label = f"round {trial}/{args.repeats}" if trial else "warm-up"
                print(f"{grid[0]} x {grid[1]}, {label}", flush=True)
                results = {name: run((name, len(cpus)), cpus, grid) for name in rng.sample(names, len(names))}
                peak = results["ex27_solution"][1]
                for name, (seconds, maximum, _) in results.items():
                    if not math.isclose(maximum, peak, rel_tol=1e-10, abs_tol=1e-12):
                        raise ValueError(f"{name}: maximum disagrees with Exercise 27")
                    if trial:
                        times[name].append(seconds)
                        writer.writerow([*grid, len(cpus), trial, name, seconds])
                stream.flush()
            baseline = times["ex29_128x32"]
            print("Program          Median ms   Min ms   Max ms   128x32 / time   Wins vs 128x32")
            for name, sample in sorted(times.items(), key=lambda item: median(item[1])):
                wins = sum(t < b for t, b in zip(sample, baseline))
                print(f"{name:16} {1000*median(sample):9.3f} {1000*min(sample):8.3f} {1000*max(sample):8.3f}"
                      f" {median(baseline)/median(sample):15.3f} {wins:5}/{args.repeats}")


if __name__ == "__main__":
    main()
