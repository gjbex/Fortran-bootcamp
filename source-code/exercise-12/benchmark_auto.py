"""Compare serial and automatically threaded stencil builds on Linux with GNU Fortran 16+."""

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
sys.path.insert(0, str(root / "source-code" / "python"))
from compare import read_field
from heat import solve


def run(case, cpus, grid, output=None, tolerance=None, *, pin=True):
    name, threads = case
    nx, ny, dt, steps = grid
    env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE",
               OMP_PLACES="threads", OMP_PROC_BIND="close" if pin else "false",
               OMP_DISPLAY_AFFINITY="TRUE" if output else "FALSE",
               OMP_AFFINITY_FORMAT="worker %n cpu %A")
    env.pop("GOMP_CPU_AFFINITY", None)
    exe = root / "build" / "release" / "bin" / name
    cmd = ["taskset", "-c", ",".join(map(str, cpus[:threads])), exe,
           "--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", str(steps)]
    if tolerance is not None:
        cmd += ["--tolerance", str(tolerance)]
    if output:
        cmd += ["-o", output]
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=120)
    if result.returncode:
        raise RuntimeError(f"{case}: {result.stderr}")
    if output:
        # GNU and Intel runtimes can print affinity on different streams.
        reports = result.stderr + "\n" + result.stdout
        workers = re.findall(r"^worker (\d+) cpu ([\d,-]+)$", reports, re.MULTILINE)
        print(name, threads, workers or "(no team reported)")
        if threads > 1:
            allowed = frozenset(cpus[:threads])
            expected = {frozenset([cpu]) for cpu in allowed} if pin else {allowed}
            if ({int(worker) for worker, _ in workers} != set(range(threads))
                    or {cpu_mask(mask) for _, mask in workers} != expected):
                raise RuntimeError(f"{name}: could not confirm the requested team and affinity. "
                                   "Check the loop directives, rebuild and verify the OpenMP runtime.")
    seconds = float(re.search(r"elapsed_seconds\s*=\s*(\S+)", result.stdout)[1])
    peak = float(re.search(r"maximum\s*=\s*(\S+)", result.stdout)[1])
    if not math.isfinite(seconds) or seconds <= 0:
        raise ValueError(f"{case}: invalid clock interval")
    rate = None
    if tolerance is not None:
        if f"steps = {steps}, stop = step limit" not in result.stdout.splitlines():
            raise ValueError(f"{case}: expected {steps} checked updates, got {result.stdout}")
        rate = float(re.search(r"max_rate\s*=\s*(\S+)", result.stdout)[1])
        if not math.isfinite(rate) or rate <= tolerance:
            raise ValueError(f"{case}: invalid final rate {rate}")
    return seconds, peak, rate


def cpu_mask(mask):
    """Expand a Linux affinity list such as 0-3,6 into logical CPU IDs."""
    cpus = set()
    for part in mask.split(","):
        first, _, last = part.partition("-")
        cpus.update(range(int(first), int(last or first) + 1))
    return frozenset(cpus)


def measure(cases, cpus, grid, repeats, tolerance=None, *, per_program=False):
    times = {case: [] for case in cases}
    print(f"\n{grid[0]} x {grid[1]}, dt={grid[2]}, steps={grid[3]}")
    rng = random.Random(21)
    for trial in range(repeats + 1):
        order = cases.copy()
        rng.shuffle(order)
        results = {case: run(case, cpus, grid, tolerance=tolerance) for case in order}
        _, peak, rate = results[cases[0]]
        for case, (seconds, maximum, final_rate) in results.items():
            if not math.isclose(maximum, peak, rel_tol=1e-10, abs_tol=1e-12):
                raise ValueError(f"{case}: maximum disagrees with baseline")
            if tolerance is not None and not math.isclose(final_rate, rate, rel_tol=1e-8, abs_tol=1e-12):
                raise ValueError(f"{case}: final rate disagrees with baseline")
            if trial:
                times[case].append(seconds)

    baseline = median(times[cases[0]])
    print("Program           Threads  Median ms    Min ms    Max ms   Speedup   Efficiency")
    for (name, threads), sample in times.items():
        mid = median(sample)
        reference = median(times[name, 1]) if per_program else baseline
        speedup = reference / mid
        print(f"{name:18}{threads:6} {1000*mid:10.3f} {1000*min(sample):9.3f} "
              f"{1000*max(sample):9.3f} {speedup:9.2f} {speedup/threads:11.1%}")
    return times


def main(openmp=False, comparison=None, tolerance=None, *, previous_id=None, grids=None):
    parser = argparse.ArgumentParser(description=__doc__)
    if comparison is not None:
        if previous_id is None:
            previous_id = comparison - 1
        parser.description = f"Compare Exercises {previous_id} and {comparison} at equal thread counts."
        parser.add_argument("--solution", action="store_true", help=f"use the supplied Exercise {comparison} solution")
    elif openmp:
        parser.description = "Compare explicit OpenMP with serial and automatically threaded stencil builds."
        parser.add_argument("--solution", action="store_true", help="use the supplied Exercise 22 solution")
    per_program = tolerance is not None or grids is not None
    if tolerance is not None:
        parser.add_argument("--fixed-steps", action="store_true", help="omit the stopping check in both programs")
    if per_program and grids is None:
        parser.add_argument("--large", action="store_true",
                            help="compare scaling up to 8193 x 8193 (just over 1 GiB for two grids)")
    parser.add_argument("--cpus", type=int, nargs="+", required=True, help="one logical CPU per physical core")
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--csv", type=Path, help="save individual time-loop measurements in seconds")
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    if len(set(args.cpus)) != len(args.cpus) or not set(args.cpus) <= os.sched_getaffinity(0):
        parser.error("Choose distinct CPU IDs available to this process")
    counts = sorted({n for n in (1, 2, 4, 8, len(args.cpus)) if n <= len(args.cpus)})
    if comparison is not None:
        candidate = f"ex{comparison}_solution" if args.solution else f"ex{comparison}"
        baseline = f"ex{previous_id}_solution"
        cases = [] if per_program else [("ex21_solution", 1)]
        for n in counts:
            cases.extend([(baseline, n), (candidate, n)])
    elif openmp:
        candidate = "ex22_solution" if args.solution else "ex22"
        cases = [("ex21_solution", 1)]
        for n in counts:
            cases.extend([(candidate, n), ("ex12_auto_loops", n), ("ex12_auto", n)])
    else:
        cases = [("ex12_concurrent_serial", 1)] + [("ex12_auto", n) for n in counts]
        cases.append(("ex12_auto_loops", counts[-1]))
    for name, _ in cases:
        if not (root / "build" / "release" / "bin" / name).is_file():
            parser.error(f"Build release target {name} first.")

    if per_program:
        if tolerance is not None and args.fixed_steps:
            tolerance = None
        print("Fixed steps" if tolerance is None else f"Tolerance {tolerance}")
        print("Speedups relative to each program's own one-thread median.")
    # Use a grid large enough to exercise GCC's threaded path during the field check.
    check = (513, 385, 1e-6, 7)
    reference = solve(*check)
    with TemporaryDirectory() as work:
        for case in cases:
            path = Path(work) / f"{case[0]}-{case[1]}.txt"
            run(case, args.cpus, check, path, tolerance)
            time, field = read_field(path)
            np.testing.assert_allclose(time, check[2] * check[3], rtol=1e-12, atol=0)
            np.testing.assert_allclose(field, reference, rtol=1e-10, atol=1e-12)
    print(f"Field checks passed. One warm-up, {args.repeats} measured rounds per grid.")
    if grids is None:
        grids = [(257, 257, 1e-6, 500), (1025, 1025, 1e-7, 60), (2049, 1537, 5e-8, 24)]
        if per_program and args.large:
            # Retain two earlier sizes as controls. Reduce dt for stability on finer grids.
            grids = grids[1:] + [(4097, 4097, 1e-8, 12), (8193, 8193, 2.5e-9, 6)]
    samples = []
    for grid in grids:
        times = measure(cases, args.cpus, grid, args.repeats, tolerance, per_program=per_program)
        if args.csv:
            for (name, threads), series in times.items():
                for trial, seconds in enumerate(series, 1):
                    samples.append((*grid, name, threads, trial, seconds))
        if comparison is not None:
            for n in counts:
                previous = times[baseline, n]
                current = times[candidate, n]
                wins = sum(a < b for a, b in zip(current, previous))
                print(f"{n} threads: Ex{previous_id} / Ex{comparison} = {median(previous)/median(current):.3f}, "
                      f"Ex{comparison} faster in {wins}/{args.repeats} rounds")
    if args.csv:
        with args.csv.open("w", newline="") as stream:
            writer = csv.writer(stream, lineterminator="\n")
            writer.writerow(["nx", "ny", "dt", "steps", "program", "threads", "round", "seconds"])
            writer.writerows(samples)


if __name__ == "__main__":
    main()
