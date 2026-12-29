"""Time three correct OpenMP counters on one saved heat field under Linux."""

import argparse
import csv
import math
import os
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

methods = ("atomic", "critical", "reduction")


def measure(exe, path, cpus, threshold, expected, repeats):
    threads = len(cpus)
    env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE",
               OMP_PLACES="threads", OMP_PROC_BIND="close", OMP_DISPLAY_AFFINITY="TRUE",
               OMP_AFFINITY_FORMAT="worker %n cpu %A")
    cmd = ["taskset", "-c", ",".join(map(str, cpus)), exe, path, "--threshold", str(threshold),
           "--method", "all", "--repeats", str(repeats + 1)]
    result = subprocess.run(cmd, text=True, capture_output=True, env=env, timeout=180)
    if result.returncode:
        raise RuntimeError(result.stderr)
    if threads > 1:
        bindings = re.findall(r"^worker (\d+) cpu (\d+)$", result.stderr, re.MULTILINE)
        if {int(cpu) for _, cpu in bindings} != set(cpus):
            raise RuntimeError(f"Cannot confirm CPU bindings: {result.stderr}")
    lines = result.stdout.splitlines()
    if lines[0] != f"reference = {expected}":
        raise ValueError(f"Expected {expected} points, got {lines[0]}")
    times = {method: [] for method in methods}
    for line in lines[1:]:
        match = re.fullmatch(r"(\w+) threads = (\d+), above = (\d+), seconds =\s*(\S+)", line)
        if not match or int(match[2]) != threads or int(match[3]) != expected:
            raise ValueError(f"Wrong team or count: {line}")
        seconds = float(match[4])
        if not math.isfinite(seconds) or seconds <= 0:
            raise ValueError(f"Invalid timer: {line}")
        times[match[1]].append(seconds)
    if any(len(sample) != repeats + 1 for sample in times.values()):
        raise ValueError("Incomplete timing results")
    return {name: sample[1:] for name, sample in times.items()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--solution", action="store_true", help="use the supplied Exercise 31 solution")
    parser.add_argument("--cpus", type=int, nargs="+", required=True, help="one available CPU ID per core")
    parser.add_argument("--repeats", type=int, default=9, help="measured rounds, preferably a multiple of three")
    parser.add_argument("--csv", type=Path, default=root / "build/ex31.csv")
    args = parser.parse_args()
    cpus = args.cpus
    if len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
        parser.error("Choose distinct available CPU IDs")
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    exe = root / "build/release/bin" / ("ex31_solution" if args.solution else "ex31")
    if not exe.is_file():
        parser.error(f"Build release target {exe.name} first")
    counts = sorted({n for n in (1, 2, 4, 8, len(cpus)) if n <= len(cpus)})
    field = solve(1025, 1025, 1e-7, 10)
    with TemporaryDirectory() as work, args.csv.open("w", newline="") as stream:
        path = Path(work) / "field.txt"
        np.savetxt(path, field, fmt="%.17g", header="1025 1025 1e-7 10")
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["threshold", "above", "threads", "method", "round", "seconds"])
        for threshold in (0.5, 1.09):
            expected = int(np.count_nonzero(field > threshold))
            print(f"Threshold {threshold}, {expected} matches ({expected/field.size:.2%})")
            print("Threads  Method      Median ms     Min ms     Max ms   Time/reduction")
            for n in counts:
                times = measure(exe, path, cpus[:n], threshold, expected, args.repeats)
                base = median(times["reduction"])
                for name, sample in times.items():
                    print(f"{n:7}  {name:10} {1000*median(sample):10.4f} {1000*min(sample):10.4f}"
                          f" {1000*max(sample):10.4f} {median(sample)/base:16.2f}", flush=True)
                    for trial, seconds in enumerate(sample, 1):
                        writer.writerow([threshold, expected, n, name, trial, seconds])


if __name__ == "__main__":
    main()
