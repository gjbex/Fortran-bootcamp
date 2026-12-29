"""Verify row ownership and compare runtime schedules for the heat stencil."""

import argparse
import csv
import math
import os
import random
import re
import subprocess
import sys
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "source-code/python"))
from heat import solve
from compare import read_field

policies = ("static", "static,1", "static,8", "dynamic,1", "dynamic,8", "guided,1", "guided,8")
plates = ("square", "triangle")


def reference(grid, plate):
    nx, ny, dt, steps = grid
    if plate == "square":
        return solve(*grid)
    field = solve(nx, ny, dt, 0)
    cold = np.arange(nx) * (ny - 1) >= np.arange(ny)[:, None] * (nx - 1)
    field[cold] = 0
    for _ in range(steps):
        center = field[1:-1, 1:-1]
        center[:] = (center + dt * (nx - 1)**2 * (field[1:-1, :-2] - 2*center + field[1:-1, 2:])
                     + dt * (ny - 1)**2 * (field[:-2, 1:-1] - 2*center + field[2:, 1:-1]))
        field[cold] = 0
    return field


def run(exe, threads, cpus, grid, plate, policy, output=None):
    nx, ny, dt, steps = grid
    env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE",
               OMP_SCHEDULE=policy, BOOTCAMP_PLATE=plate)
    cmd = [exe, "--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", str(steps)]
    if cpus:
        env.update(OMP_PLACES="threads", OMP_PROC_BIND="close", OMP_DISPLAY_AFFINITY="TRUE" if output else "FALSE",
                   OMP_AFFINITY_FORMAT="worker %n cpu %A")
        cmd = ["taskset", "-c", ",".join(map(str, cpus)), *cmd]
    if output:
        cmd += ["-o", output]
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=60)
    if result.returncode:
        raise RuntimeError(result.stderr)
    if cpus and output and threads > 1:
        bindings = re.findall(r"^worker (\d+) cpu (\d+)$", result.stderr, re.MULTILINE)
        if {int(cpu) for _, cpu in bindings} != set(cpus):
            raise RuntimeError(f"Unexpected CPU bindings: {result.stderr}")
    text = result.stdout
    if f"threads = {threads}" not in text.splitlines():
        raise ValueError(f"Expected {threads} threads. Check the runtime calls and OMP_THREAD_LIMIT.\n{text}")
    seconds = float(re.search(r"elapsed_seconds\s*=\s*(\S+)", text)[1])
    peak = float(re.search(r"maximum\s*=\s*(\S+)", text)[1])
    imbalance = None
    if steps:
        work = [tuple(map(int, row)) for row in re.findall(r"thread (\d+) rows (\d+) points (\d+)", text)]
        if [t for t, _, _ in work] != list(range(threads)) or sum(r for _, r, _ in work) != ny-2:
            raise ValueError(f"Incorrect row totals\n{text}")
        points = [p for _, _, p in work]
        total = sum(points)
        imbalance = threads * max(points) / total if total else 0
        if output:
            owners = list(map(int, re.search(r"last_row_owners = (.*)", text)[1].split()))
            if len(owners) != ny-2 or not all(0 <= t < threads for t in owners):
                raise ValueError(f"Invalid thread IDs\n{text}")
            if policy.startswith("static,"):
                chunk = int(policy.split(",")[1])
                if owners != [(k // chunk) % threads for k in range(ny-2)]:
                    raise ValueError(f"Incorrect assignment for {policy}. Check schedule(runtime).\n{text}")
            counts = [sum(plate == "square" or i*(ny-1) < j*(nx-1) for i in range(1, nx-1))
                      for j in range(1, ny-1)]
            for t, rows, updates in work:
                if rows != owners.count(t) or updates != sum(c for c, owner in zip(counts, owners) if owner == t):
                    raise ValueError(f"Incorrect point counts\n{text}")
    return seconds, peak, imbalance


def check(exe, threads, cpus):
    with TemporaryDirectory() as work:
        path = Path(work) / "field.txt"
        for plate in plates:
            for grid in [(37, 26, 1e-4, 7), (14, 14, 1e-4, 2), (9, 5, 1e-4, 0)]:
                expected = reference(grid, plate)
                for policy in policies:
                    run(exe, threads, cpus, grid, plate, policy, path)
                    time, field = read_field(path)
                    np.testing.assert_allclose(time, grid[2]*grid[3], rtol=1e-12, atol=0)
                    np.testing.assert_allclose(field, expected, rtol=1e-10, atol=1e-12, equal_nan=False)
    print("Field and scheduling checks passed.", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--solution", action="store_true", help="time the supplied solution")
    parser.add_argument("--cpus", nargs="+", type=int, help="one available logical CPU per physical core")
    parser.add_argument("--repeats", type=int, default=8)
    parser.add_argument("--csv", type=Path, default=root / "build/ex30.csv")
    parser.add_argument("--check", type=Path, metavar="EXE", help="only check the specified executable")
    parser.add_argument("--threads", type=int, default=4, help="team size for --check")
    args = parser.parse_args()
    if args.check:
        if args.threads < 1:
            parser.error("--threads must be positive")
        check(args.check.resolve(), args.threads, None)
        return
    cpus = args.cpus
    if not cpus or len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
        parser.error("Use --cpus with distinct available CPU IDs")
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    exe = root / "build/release/bin" / ("ex30_solution" if args.solution else "ex30")
    if not exe.is_file():
        parser.error(f"Build release target {exe.name} first")
    check(exe, len(cpus), cpus)
    grid = (1026, 1026, 1e-7, 120)
    rng = random.Random(30)
    with args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["plate", "threads", "round", "schedule", "seconds", "last_max_over_mean"])
        for plate in plates:
            samples = {policy: [] for policy in policies}
            print(f"{plate}: warm-up and {args.repeats} rounds", flush=True)
            for trial in range(args.repeats + 1):
                results = {p: run(exe, len(cpus), cpus, grid, plate, p) for p in rng.sample(policies, len(policies))}
                for policy, (seconds, peak, imbalance) in results.items():
                    if not math.isclose(peak, results["static"][1], rel_tol=1e-10, abs_tol=1e-12):
                        raise ValueError(f"{policy}: peak disagrees with static")
                    if not math.isfinite(seconds) or seconds <= 0:
                        raise ValueError("Invalid clock interval")
                    if trial:
                        writer.writerow([plate, len(cpus), trial, policy, seconds, imbalance])
                        samples[policy].append((seconds, imbalance))
            print("Schedule    Median ms    Min ms    Max ms   Static/time   Max/mean")
            baseline = median(s for s, _ in samples["static"])
            for policy, pairs in samples.items():
                times, loads = zip(*pairs)
                print(f"{policy:11} {1000*median(times):9.3f} {1000*min(times):9.3f} {1000*max(times):9.3f}"
                      f" {baseline/median(times):13.3f} {median(loads):10.3f}")


if __name__ == "__main__":
    main()
