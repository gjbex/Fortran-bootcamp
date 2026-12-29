"""Measure an empirical Roofline for the Exercise 27 fixed-step stencil on Linux."""

import argparse
import csv
import math
import os
import random
import subprocess
import sys
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "source-code" / "exercise-12"))
from benchmark_auto import read_field, run, solve

grid = (4097, 4097, 1e-8, 12)
flops = 10
useful_bytes = 16
intensity = flops / useful_bytes


def calibrate(cpus):
    env = dict(os.environ, OMP_NUM_THREADS=str(len(cpus)), OMP_DYNAMIC="FALSE",
               OMP_PLACES="threads", OMP_PROC_BIND="close")
    exe = root / "build/release/bin/ex28_calibrate"
    output = subprocess.check_output(["taskset", "-c", ",".join(map(str, cpus)), exe],
                                     env=env, text=True, timeout=120)
    values = dict(line.split(" = ") for line in output.splitlines())
    bandwidth, compute = float(values["GB/s"]), float(values["GFLOP/s"])
    if int(values["threads"]) != len(cpus) or not all(math.isfinite(x) and x > 0 for x in (bandwidth, compute)):
        raise ValueError(f"Invalid calibration: {output}")
    return bandwidth, compute


def summarise(samples):
    nx, ny, _, steps = grid
    print("Threads  GB/s  Compute  Ridge  Median ms  GFLOP/s  Useful GB/s  Model  Attained")
    for threads, rows in samples.items():
        bandwidth, compute, seconds = map(median, zip(*rows))
        updates = (nx - 2) * (ny - 2) * steps / seconds / 1e9
        rate = updates * flops
        roof = min(compute, bandwidth * intensity)
        print(f"{threads:7} {bandwidth:5.2f} {compute:8.2f} {compute/bandwidth:6.2f} "
              f"{1000*seconds:10.2f} {rate:8.2f} {updates*useful_bytes:12.2f} {roof:6.2f} {rate/roof:9.1%}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cpus", type=int, nargs="+", required=True, help="one available CPU ID per core")
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--csv", type=Path, default=root / "build/roofline.csv")
    args = parser.parse_args()
    cpus = args.cpus
    if len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
        parser.error("Choose distinct available CPU IDs")
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    for name in ("ex27_solution", "ex28_calibrate"):
        if not (root / "build/release/bin" / name).is_file():
            parser.error(f"Build release target {name} first")
    counts = sorted({n for n in (1, 2, 4, 8, len(cpus)) if n <= len(cpus)})
    check = (513, 385, 1e-6, 7)
    reference = solve(*check)
    with TemporaryDirectory() as work:
        path = Path(work) / "check.txt"
        for n in counts:
            run(("ex27_solution", n), cpus, check, path)
            time, field = read_field(path)
            np.testing.assert_allclose(time, check[2] * check[3], rtol=1e-12)
            np.testing.assert_allclose(field, reference, rtol=1e-10, atol=1e-12)

    samples = {n: [] for n in counts}
    rng = random.Random(28)
    peak = None
    for trial in range(args.repeats + 1):
        print(f"Round {trial}/{args.repeats}" if trial else "Warm-up", flush=True)
        for n in rng.sample(counts, len(counts)):
            bandwidth, compute = calibrate(cpus[:n])
            seconds, maximum, _ = run(("ex27_solution", n), cpus, grid)
            if peak is None:
                peak = maximum
            if not math.isclose(maximum, peak, rel_tol=1e-10, abs_tol=1e-12):
                raise ValueError("Stencil maxima disagree")
            if trial:
                samples[n].append((bandwidth, compute, seconds))
    with args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["threads", "round", "scale_GB_s", "compute_GFLOP_s", "stencil_seconds"])
        for n, rows in samples.items():
            for trial, row in enumerate(rows, 1):
                writer.writerow([n, trial, *row])
    summarise(samples)
    print(f"Raw samples saved to {args.csv}")


if __name__ == "__main__":
    main()
