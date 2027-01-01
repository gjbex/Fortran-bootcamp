"""Compare OpenMP search strategies on fixed CPU allocations under Linux."""

import argparse
import csv
import os
import random
import re
import subprocess
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

from reference import generate, read_results, search


def configurations(counts):
    yield "serial", 1, 1
    for p in counts:
        yield "rows", 1, p
        yield "cases", p, 1
        yield "tasks", p, 1
        if p >= 4 and p % 2 == 0:
            yield "nested", p // 2, 2


def run(exe, config, measurements, output, cpus=None):
    method, outer, inner = config
    count = outer * inner
    nested = method == "nested"
    env = dict(os.environ, OMP_DYNAMIC="FALSE", OMP_THREAD_LIMIT=str(count),
               OMP_NUM_THREADS=f"{outer},{inner}" if nested else str(count),
               OMP_MAX_ACTIVE_LEVELS="2" if nested else "1")
    cmd = [exe, method, measurements, output]
    if cpus:
        cmd = ["taskset", "-c", ",".join(map(str, cpus[:count])), *cmd]
        env.update(OMP_PLACES="threads", OMP_PROC_BIND="spread,close" if nested else "close")
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=180)
    if result.returncode:
        raise RuntimeError(f"{config}: {result.stderr}")
    if f"teams = {outer} x {inner}" not in result.stdout.splitlines():
        raise RuntimeError(f"Expected {config}, check directives and runtime settings: {result.stdout}")
    elapsed = float(re.search(r"elapsed_seconds\s*=\s*(\S+)", result.stdout)[1])
    if not np.isfinite(elapsed) or elapsed <= 0:
        raise ValueError("Invalid search time")
    return elapsed


def measure(exe, n, args, work, writer):
    observations, output = work / "observations.txt", work / "results.txt"
    observed = generate(observations, n)
    # Check every prediction at every position using a separate implementation.
    expected = search(n, observed)
    best = expected[:, 2].argmin()
    if np.count_nonzero(expected[:, 2] < 1e-12) != 1 or not np.array_equal(expected[best, :2], [7/16, 9/16]):
        raise ValueError("Expected one identifiable heater")
    counts = sorted({min(p, len(args.cpus)) for p in (1, 2, 4, 8, len(args.cpus))})
    samples = {config: [] for config in configurations(counts)}
    rng = random.Random(34)
    for trial in range(args.repeats + 1):
        for config in rng.sample(list(samples), len(samples)):
            elapsed = run(exe, config, observations, output, args.cpus)
            data = read_results(output, n, observed)
            np.testing.assert_allclose(data, expected, rtol=1e-10, atol=1e-12)
            if data[:, 2].argmin() != best:
                raise ValueError("Wrong minimiser")
            if trial:
                samples[config].append(elapsed)
                writer.writerow([n, trial, *config, elapsed])
        print(f"Grid {n}, round {trial}/{args.repeats} checked", flush=True)
    baseline = samples["serial", 1, 1]
    print("Strategy  teams   median ms   min ms   max ms  speedup")
    for (name, outer, inner), times in samples.items():
        print(f"{name:9} {outer}x{inner} {1000*median(times):11.3f} {1000*min(times):8.3f} "
              f"{1000*max(times):8.3f} {median(baseline)/median(times):8.2f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cpus", required=True, nargs="+", type=int, help="one available logical CPU per core")
    parser.add_argument("--solution", action="store_true", help="use the completed implementation")
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--grids", nargs="+", type=int, default=[33, 65, 129])
    parser.add_argument("--csv", type=Path, default=Path("build/heat-search.csv"))
    args = parser.parse_args()
    if args.repeats < 1 or len(set(args.cpus)) != len(args.cpus) or not set(args.cpus) <= os.sched_getaffinity(0):
        parser.error("Use positive repeats and distinct CPU IDs available to this process")
    exe = Path(__file__).resolve().parents[2] / "build/release/bin/heater_search"
    if args.solution:
        exe = exe.with_name("heater_search_solution")
    if not exe.is_file():
        parser.error(f"Build release target {exe.name} first")
    with TemporaryDirectory() as work, args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["grid", "round", "method", "case_threads", "row_threads", "seconds"])
        for n in args.grids:
            measure(exe, n, args, Path(work), writer)
            stream.flush()


if __name__ == "__main__":
    main()
