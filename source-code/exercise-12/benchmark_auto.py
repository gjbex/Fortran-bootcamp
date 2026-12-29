"""Compare serial and automatically threaded stencil builds on Linux with GNU Fortran 16+."""

import argparse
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


def run(case, cpus, grid, output=None):
    name, threads = case
    nx, ny, dt, steps = grid
    env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE",
               OMP_PLACES="threads", OMP_PROC_BIND="close", OMP_DISPLAY_AFFINITY="TRUE" if output else "FALSE",
               OMP_AFFINITY_FORMAT="worker %n cpu %A")
    exe = root / "build" / "release" / "bin" / name
    cmd = ["taskset", "-c", ",".join(map(str, cpus[:threads])), exe,
           "--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", str(steps)]
    if output:
        cmd += ["-o", output]
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=120)
    if result.returncode:
        raise RuntimeError(f"{case}: {result.stderr}")
    if output:
        print(name, threads, result.stderr.strip() or "(no team reported)")
        if threads > 1:
            workers = re.findall(r"^worker (\d+) cpu (\d+)$", result.stderr, re.MULTILINE)
            if ({int(worker) for worker, _ in workers} != set(range(threads))
                    or {int(cpu) for _, cpu in workers} != set(cpus[:threads])):
                raise RuntimeError(f"{name}: could not confirm the requested team and affinity. "
                                   "Check the loop directives, rebuild and verify the OpenMP runtime.")
    seconds = float(re.search(r"elapsed_seconds\s*=\s*(\S+)", result.stdout)[1])
    peak = float(re.search(r"maximum\s*=\s*(\S+)", result.stdout)[1])
    if not math.isfinite(seconds) or seconds <= 0:
        raise ValueError(f"{case}: invalid clock interval")
    return seconds, peak


def measure(cases, cpus, grid, repeats):
    times = {case: [] for case in cases}
    print(f"\n{grid[0]} x {grid[1]}, dt={grid[2]}, steps={grid[3]}")
    rng = random.Random(21)
    for trial in range(repeats + 1):
        order = cases.copy()
        rng.shuffle(order)
        results = {case: run(case, cpus, grid) for case in order}
        peak = results[cases[0]][1]
        for case, (seconds, maximum) in results.items():
            if not math.isclose(maximum, peak, rel_tol=1e-10, abs_tol=1e-12):
                raise ValueError(f"{case}: maximum disagrees with serial run")
            if trial:
                times[case].append(seconds)

    baseline = median(times[cases[0]])
    print("Program           Threads  Median ms    Min ms    Max ms   Speedup   Efficiency")
    for (name, threads), sample in times.items():
        mid = median(sample)
        speedup = baseline / mid
        print(f"{name:18}{threads:6} {1000*mid:10.3f} {1000*min(sample):9.3f} "
              f"{1000*max(sample):9.3f} {speedup:9.2f} {speedup/threads:11.1%}")


def main(openmp=False):
    parser = argparse.ArgumentParser(description=__doc__)
    if openmp:
        parser.description = "Compare explicit OpenMP with serial and automatically threaded stencil builds."
        parser.add_argument("--solution", action="store_true", help="use the supplied Exercise 22 solution")
    parser.add_argument("--cpus", type=int, nargs="+", required=True, help="one logical CPU per physical core")
    parser.add_argument("--repeats", type=int, default=6)
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    if len(set(args.cpus)) != len(args.cpus) or not set(args.cpus) <= os.sched_getaffinity(0):
        parser.error("Choose distinct CPU IDs available to this process")
    counts = sorted({n for n in (1, 2, 4, 8, len(args.cpus)) if n <= len(args.cpus)})
    if openmp:
        candidate = "ex22_solution" if args.solution else "ex22"
        cases = [("ex12_baseline", 1)]
        for n in counts:
            cases.extend([(candidate, n), ("ex12_auto_loops", n), ("ex12_auto", n)])
    else:
        cases = [("ex12_solution", 1)] + [("ex12_auto", n) for n in counts]
        cases.append(("ex12_auto_loops", counts[-1]))
    for name, _ in cases:
        if not (root / "build" / "release" / "bin" / name).is_file():
            parser.error(f"Build release target {name} first.")

    # Use a grid large enough to exercise GCC's threaded path during the field check.
    check = (513, 385, 1e-6, 7)
    reference = solve(*check)
    with TemporaryDirectory() as work:
        for case in cases:
            path = Path(work) / f"{case[0]}-{case[1]}.txt"
            run(case, args.cpus, check, path)
            time, field = read_field(path)
            np.testing.assert_allclose(time, check[2] * check[3], rtol=1e-12, atol=0)
            np.testing.assert_allclose(field, reference, rtol=1e-10, atol=1e-12)
    print(f"Field checks passed. One warm-up, {args.repeats} measured rounds per grid.")
    for grid in [(257, 257, 1e-6, 500), (1025, 1025, 1e-7, 60), (2049, 1537, 5e-8, 24)]:
        measure(cases, args.cpus, grid, args.repeats)


if __name__ == "__main__":
    main()
