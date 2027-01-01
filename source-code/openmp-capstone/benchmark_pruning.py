"""Benchmark early termination on one grid with a fixed CPU budget (Linux)."""

import argparse
import csv
import os
import random
import re
import subprocess
from collections import defaultdict
from itertools import product
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

from pruning import MODES, ORDERS, POLICIES, check_trials
from reference import generate, search


def run_trial(exe, measurements, output, config, n, observed, expected, cpus=None):
    policy, mode, order, threads = config
    env = dict(os.environ, OMP_DYNAMIC="FALSE", OMP_THREAD_LIMIT=str(threads),
               OMP_NUM_THREADS=str(threads), OMP_MAX_ACTIVE_LEVELS="1")
    cmd = [exe, policy, measurements, output, mode, order]
    if cpus:
        cmd = ["taskset", "-c", ",".join(map(str, cpus[:threads])), *cmd]
        env.update(OMP_PLACES="threads", OMP_PROC_BIND="close")
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=300)
    if result.returncode:
        raise RuntimeError(f"{config}: {result.stderr}")
    steps, workers, winner = check_trials(output, n, observed, expected, config)
    if f"candidate = {winner + 1}," not in result.stdout:
        raise ValueError("Incorrect reported minimiser")
    elapsed = float(re.search(r"elapsed_seconds\s*=\s*(\S+)", result.stdout)[1])
    if not np.isfinite(elapsed) or elapsed <= 0:
        raise ValueError("Invalid timing")
    loads = np.bincount(workers, weights=steps, minlength=threads).astype(int)
    completed = int(np.sum(steps == observed.shape[0]))
    updates = int(steps.sum()) * ((n-1)//16)**2 * (n-2)**2
    return (elapsed, steps.sum(), updates, completed, len(steps)-completed, winner+1, *loads)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--solution", action="store_true")
    parser.add_argument("--cpus", required=True, nargs="+", type=int)
    parser.add_argument("--grid", type=int, default=129)
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--csv", type=Path, default=Path("build/pruning.csv"))
    args = parser.parse_args()
    threads = len(args.cpus)
    if args.repeats < 1 or len(set(args.cpus)) != threads or not set(args.cpus) <= os.sched_getaffinity(0):
        parser.error("Use positive repeats and distinct available CPU IDs")
    name = "heater_search_solution" if args.solution else "heater_search"
    exe = Path(__file__).resolve().parents[2] / "build/release/bin" / name
    configs = list(product(POLICIES, MODES, ORDERS, [threads]))
    if threads > 1:
        configs.extend(product(["static"], MODES, ORDERS, [1]))
    rng = random.Random(35)
    samples = defaultdict(list)
    with TemporaryDirectory() as work, args.csv.open("w", newline="") as stream:
        measurements, output = Path(work)/"data.txt", Path(work)/"results.txt"
        observed = generate(measurements, args.grid)
        expected = search(args.grid, observed)
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["grid", "round", "policy", "mode", "order", "threads", "seconds",
                         "intervals", "updates", "completed", "pruned", "winner",
                         *(f"thread_{i}" for i in range(threads))])
        for r in range(args.repeats + 1):
            for config in rng.sample(configs, len(configs)):
                values = run_trial(exe, measurements, output, config, args.grid, observed, expected, args.cpus)
                if r:
                    writer.writerow([args.grid, r, *config, *values, *([""] * (threads-config[-1]))])
                    samples[config].append(values)
            stream.flush()
            print(f"Checked round {r}/{args.repeats}", flush=True)
    print("Order   Mode   Policy Threads  Median ms    Range ms    Median intervals")
    for config in sorted(configs, key=lambda c: (c[2], c[1], c[3], c[0])):
        policy, mode, order, count = config
        seconds, intervals = np.array(samples[config]).T[:2]
        print(f"{order:7} {mode:6} {policy:7} {count} {1000*median(seconds):10.2f}"
              f" {1000*min(seconds):7.2f}–{1000*max(seconds):6.2f} {median(intervals):7.1f}")


if __name__ == "__main__":
    main()
