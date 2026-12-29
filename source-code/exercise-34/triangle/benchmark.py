"""Compare eight ways to schedule three-step tiles on the triangular plate."""

import argparse
import csv
import math
import os
import random
import re
import subprocess
from itertools import product
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

root = Path(__file__).resolve().parents[3]
cases = list(product(("dense", "active"), ("static", "static,1", "dynamic,1", "tasks")))


def expected_tiles(nx, ny, enumeration):
    # Zero-based indices. A tile is active if its upper left corner satisfies x < y.
    return sum(enumeration == "dense" or i * (ny-1) < min(j+31, ny-2) * (nx-1)
               for j in range(1, ny-1, 32) for i in range(1, nx-1, 128))


def run(exe, grid, case, cpus, output=None):
    nx, ny, dt, steps = grid
    enumeration, policy = case
    threads = len(cpus) if cpus else 4
    env = dict(os.environ, BOOTCAMP_PLATE="triangle", OMP_SCHEDULE="static",
               OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE",
               EX34_ENUMERATION=enumeration, EX34_SCHEDULE=policy)
    cmd = [exe, "--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", str(steps)]
    if output:
        cmd += ["-o", output]
    if cpus:
        env.update(OMP_PLACES="threads", OMP_PROC_BIND="close", OMP_DISPLAY_AFFINITY="TRUE" if output else "FALSE",
                   OMP_AFFINITY_FORMAT="worker %n cpu %A")
        cmd = ["taskset", "-c", ",".join(map(str, cpus)), *cmd]
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=120)
    if result.returncode:
        raise RuntimeError(result.stderr)
    if cpus and output and threads > 1:
        bindings = re.findall(r"^worker (\d+) cpu (\d+)$", result.stderr, re.MULTILINE)
        if {int(cpu) for _, cpu in bindings} != set(cpus):
            raise RuntimeError(f"Unexpected CPU bindings: {result.stderr}")
    text = result.stdout
    if exe.stem == "ex30_solution":
        return
    tiles = expected_tiles(nx, ny, enumeration)
    if (f"enumeration = {enumeration}, schedule = {policy}" not in text.splitlines()
            or f"threads = {threads}, tiles = {tiles}" not in text.splitlines()):
        raise ValueError(f"Unexpected configuration or tile count: {text}")
    seconds = float(re.search(r"elapsed_seconds\s*=\s*(\S+)", text)[1])
    peak = float(re.search(r"maximum\s*=\s*(\S+)", text)[1])
    if not math.isfinite(seconds) or seconds <= 0 or not math.isfinite(peak):
        raise ValueError(text)
    return seconds, peak


def check(exe, reference, cpus=None):
    grids = [(3, 3, 1e-6, 3), (131, 35, 1e-6, 0), (131, 35, 1e-6, 4),
             (260, 67, 1e-6, 6), (97, 227, 1e-6, 8), (521, 521, 1e-7, 9)]
    with TemporaryDirectory() as work:
        path = Path(work) / "field.txt"
        for nx, ny, dt, steps in grids:
            grid = nx, ny, dt, steps
            run(reference, grid, cases[0], cpus, path)
            expected = np.loadtxt(path)
            cold = np.arange(nx)*(ny-1) >= np.arange(ny)[:, None]*(nx-1)
            for case in cases:
                path.unlink()
                run(exe, grid, case, cpus, path)
                with path.open() as stream:
                    marker, x, y, interval, count = stream.readline().split()
                assert (marker, int(x), int(y), float(interval), int(count)) == ("#", nx, ny, dt, steps)
                field = np.loadtxt(path)
                np.testing.assert_array_equal(field[cold], 0)
                np.testing.assert_allclose(field, expected, rtol=1e-10, atol=1e-12,
                                           equal_nan=False, err_msg=f"{case}, {grid}")
    print("All eight variants matched Exercise 30 on six cases.", flush=True)


def benchmark(exe, cpus, repeats, output):
    rng = random.Random(34)
    with output.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["nx", "ny", "dt", "steps", "threads", "round", "enumeration", "schedule", "tiles", "seconds"])
        for grid in [(1025, 1025, 1e-7, 60), (4097, 4097, 1e-8, 12)]:
            print(f"{grid[0]} x {grid[1]}, {len(cpus)} threads, {repeats} rounds after warm-up", flush=True)
            samples = {case: [] for case in cases}
            for trial in range(repeats + 1):
                results = {case: run(exe, grid, case, cpus) for case in rng.sample(cases, len(cases))}
                for case, (seconds, peak) in results.items():
                    if not math.isclose(peak, results[cases[0]][1], rel_tol=1e-10, abs_tol=1e-12):
                        raise ValueError(f"Maximum disagrees for {case}")
                    if trial:
                        tiles = expected_tiles(*grid[:2], case[0])
                        writer.writerow([*grid, len(cpus), trial, *case, tiles, seconds])
                        samples[case].append(1000 * seconds)
                stream.flush()
            print("List     Schedule    Tiles   Median ms    Min ms    Max ms   Dense static / time")
            for (mode, policy), values in samples.items():
                ratio = median(samples[cases[0]]) / median(values)
                print(f"{mode:8} {policy:10} {expected_tiles(*grid[:2], mode):6} {median(values):11.3f}"
                      f" {min(values):9.3f} {max(values):9.3f} {ratio:12.3f}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", type=Path, metavar="BIN_DIR", help="only check executables in this directory")
    parser.add_argument("--cpus", type=int, nargs="+", help="one available logical CPU ID per core")
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--csv", type=Path, default=root / "build/ex34-triangle.csv")
    args = parser.parse_args()
    binaries = args.check or root / "build/release/bin"
    exe, reference = binaries / "ex34_triangle", binaries / "ex30_solution"
    if not args.check:
        cpus = args.cpus
        if not cpus or len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
            parser.error("Use --cpus with distinct available CPU IDs")
        if args.repeats < 1:
            parser.error("--repeats must be positive")
    check(exe, reference, args.cpus)
    if not args.check:
        benchmark(exe, args.cpus, args.repeats, args.csv)


if __name__ == "__main__":
    main()
