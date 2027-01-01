"""Time serial spatial blocking against Exercise 21 on one Linux CPU."""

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


middle = (1025, 1025, 1e-7, 60)
wide = (65537, 137, 1e-10, 4)
grids = [(257, 257, 1e-6, 500), middle, (2049, 2049, 5e-8, 24),
         (4097, 4097, 1e-8, 12), wide, (wide[1], wide[0], *wide[2:])]


def check(programs, cpu):
    # One extra interior point in both directions for every tile shape.
    grid = (515, 131, 1e-6, 7)
    reference = solve(*grid)
    with TemporaryDirectory() as work:
        for name in programs:
            path = Path(work) / f"{name}.txt"
            run((name, 1), [cpu], grid, path)
            time, field = read_field(path)
            np.testing.assert_allclose(time, grid[2] * grid[3], rtol=1e-12, atol=0)
            np.testing.assert_allclose(field, reference, rtol=1e-10, atol=1e-12)
    print("All field checks passed.", flush=True)


def measure(programs, grid, args, writer):
    rng = random.Random(args.seed)
    samples = {name: [] for name in programs}
    print(f"Grid {grid}, CPU {args.cpu}", flush=True)
    for trial in range(args.repeats + 1):
        order = rng.sample(list(programs), len(programs))
        results = {name: run((name, 1), [args.cpu], grid) for name in order}
        peak = results["ex21_solution"][1]
        for name, (seconds, maximum, _) in results.items():
            if not math.isclose(maximum, peak, rel_tol=1e-10, abs_tol=1e-12):
                raise ValueError(f"{name}: maximum disagrees with Exercise 21")
            if trial:
                samples[name].append(seconds)
                writer.writerow([*grid, args.cpu, trial, name, *programs[name], seconds])

    baseline = samples["ex21_solution"]
    print("Program              Median ms    Min ms    Max ms   Speedup   Wins")
    for name in sorted(samples, key=lambda key: median(samples[key])):
        times = samples[name]
        wins = sum(t < b for t, b in zip(times, baseline))
        score = "-" if name == "ex21_solution" else f"{wins}/{args.repeats}"
        print(f"{name:20} {1000*median(times):9.3f} {1000*min(times):9.3f} {1000*max(times):9.3f}"
              f" {median(baseline)/median(times):9.3f} {score:>6}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cpu", required=True, type=int, help="available logical CPU ID")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--solution", action="store_true", help="use the supplied solution instead of your starter")
    mode.add_argument("--tiles", action="store_true", help="sweep 25 solution tile shapes on two grids")
    mode.add_argument("--confirm", nargs="+", metavar="WIDTHxHEIGHT",
                      help="retest selected tile shapes on the two sweep grids")
    parser.add_argument("--seed", type=int, default=21, help="seed for shuffling run order")
    parser.add_argument("--large", action="store_true", help="also test 8193 squared (over 1 GiB for the arrays)")
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--csv", type=Path, help="output file for individual measurements")
    args = parser.parse_args()
    if not hasattr(os, "sched_getaffinity") or args.cpu not in os.sched_getaffinity(0):
        parser.error("Choose an available CPU on Linux or WSL with taskset")
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    if (args.tiles or args.confirm) and args.large:
        parser.error("--large is for the grid comparison only")

    programs = {"ex21_solution": ("", "")}
    if args.tiles or args.confirm:
        selected = set(args.confirm or [])
        for width in (32, 64, 128, 256, 512):
            for height in (8, 16, 32, 64, 128):
                shape = f"{width}x{height}"
                if args.confirm and shape not in selected:
                    continue
                selected.discard(shape)
                name = "spatial_solution" if (width, height) == (128, 32) else f"spatial_{shape}"
                programs[name] = (width, height)
        if selected:
            parser.error(f"Shapes outside the sweep: {', '.join(sorted(selected))}")
        cases = [middle, wide]
    else:
        programs["spatial_solution" if args.solution else "spatial"] = (128, 32)
        cases = grids.copy()
        if args.large:
            cases.append((8193, 8193, 2.5e-9, 6))
    for name in programs:
        if not (root / "build/release/bin" / name).is_file():
            parser.error(f"Missing release executable {name}. Build the benchmark targets first.")
    check(programs, args.cpu)
    filename = "spatial-tiles.csv" if args.tiles else "spatial-grids.csv"
    if args.confirm:
        filename = "spatial-confirm.csv"
    with (args.csv or root / "build" / filename).open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["nx", "ny", "dt", "steps", "cpu", "round", "program", "tile_x", "tile_y", "seconds"])
        for grid in cases:
            measure(programs, grid, args, writer)
            stream.flush()


if __name__ == "__main__":
    main()
