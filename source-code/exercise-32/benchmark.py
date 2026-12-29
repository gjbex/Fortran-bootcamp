"""Check histogram counts and compare mean reproducibility and timings."""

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

methods = ("ordinary", "fixed")
schedules = ("static", "dynamic,1")


def reference(field):
    mean = math.fsum(field.flat) / field.size
    edges = [-np.inf, 0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, np.inf]
    histogram = np.histogram(field, bins=edges)[0].tolist()
    return mean, histogram


def run(exe, path, threads, schedule, repeats, expected, cpus=None):
    env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE", OMP_SCHEDULE=schedule)
    cmd = [exe, path, "--repeats", str(repeats)]
    if cpus:
        env.update(OMP_PLACES="threads", OMP_PROC_BIND="close", OMP_DISPLAY_AFFINITY="TRUE",
                   OMP_AFFINITY_FORMAT="worker %n cpu %A")
        cmd = ["taskset", "-c", ",".join(map(str, cpus)), *cmd]
    result = subprocess.run(cmd, env=env, text=True, capture_output=True, timeout=120)
    if result.returncode:
        raise RuntimeError(result.stderr)
    if cpus and threads > 1:
        bindings = re.findall(r"^worker (\d+) cpu (\d+)$", result.stderr, re.MULTILINE)
        if {int(cpu) for _, cpu in bindings} != set(cpus):
            raise RuntimeError(f"Unexpected CPU bindings: {result.stderr}")
    lines = result.stdout.splitlines()
    samples = {name: [] for name in methods}
    if len(lines) != 4 * repeats:
        raise ValueError(f"Unexpected output: {result.stdout}")
    for line, bins in zip(lines[::2], lines[1::2]):
        method, info = line.split(" ", 1)
        values = dict(item.split(" = ") for item in info.split(", "))
        mean = float(values["mean"])
        bits = values["bits"]
        seconds = float(values["seconds"])
        if int(values["threads"]) != threads:
            raise ValueError(f"Expected {threads} threads. Check the directives and OMP_THREAD_LIMIT.\n{line}")
        if not math.isclose(mean, expected[0], rel_tol=1e-10, abs_tol=1e-12):
            raise ValueError(f"Mean disagrees with math.fsum: {line}")
        if bits != f"{np.float64(mean).view(np.uint64):016X}":
            raise ValueError(f"Incorrect bit pattern: {line}")
        if list(map(int, bins.removeprefix("histogram =").split())) != expected[1]:
            raise ValueError(f"Expected {expected[1]}, got {bins}")
        if cpus and (not math.isfinite(seconds) or seconds <= 0):
            raise ValueError("Invalid clock interval")
        samples[method].append((mean, bits, seconds))
    if any(len(rows) != repeats for rows in samples.values()):
        raise ValueError("Incomplete samples")
    return samples


def check(exe):
    example = root / "source-code/exercise-13/example.txt"
    with TemporaryDirectory() as work:
        edges = Path(work) / "edges.txt"
        # Exact edges, both tails and values immediately adjacent to a boundary.
        field = np.array([[-1, 0, 0.25, 0.5, 0.75], [1, 1.25, 1.5, 1.75, 2],
                          [np.nextafter(1., 0.), 1., np.nextafter(1., 2.), 3., 0.]])
        np.savetxt(edges, field, fmt="%.17g", header="5 3 0.01 0")
        plate = Path(work) / "plate.txt"
        np.savetxt(plate, solve(129, 83, 1e-5, 7), fmt="%.17g", header="129 83 1e-5 7")
        for path in (example, edges, plate):
            expected = reference(np.loadtxt(path))
            fixed = set()
            for n in (1, 2, 4):
                for schedule in schedules:
                    samples = run(exe, path, n, schedule, 3, expected)
                    fixed.update(bits for _, bits, _ in samples["fixed"])
            if len(fixed) != 1:
                raise ValueError(f"Fixed-order mean changed for {path.name}")
    print("Means, bit patterns, team sizes and all histogram bins checked.")


def benchmark(exe, cpus, repeats, output):
    counts = sorted({n for n in (1, 2, 4, 8, len(cpus)) if n <= len(cpus)})
    field = solve(1025, 1025, 1e-7, 10)
    expected = reference(field)
    print(f"Reference mean {expected[0]:.17g}, histogram {expected[1]}")
    print("Schedule   Threads  Method     Median ms    Min ms    Max ms   Patterns   Max abs error")
    fixed = set()
    with TemporaryDirectory() as work, output.open("w", newline="") as stream:
        path = Path(work) / "plate.txt"
        np.savetxt(path, field, fmt="%.17g", header="1025 1025 1e-7 10")
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["schedule", "threads", "method", "round", "mean", "bits", "seconds"])
        for schedule in schedules:
            for n in counts:
                samples = run(exe, path, n, schedule, repeats + 1, expected, cpus[:n])
                fixed.update(bits for _, bits, _ in samples["fixed"])
                for method, rows in samples.items():
                    # Discard one warm-up per method before measuring variation.
                    means, bits, seconds = zip(*rows[1:])
                    error = max(abs(x - expected[0]) for x in means)
                    print(f"{schedule:10} {n:7}  {method:9} {1000*median(seconds):10.4f}"
                          f" {1000*min(seconds):9.4f} {1000*max(seconds):9.4f}"
                          f" {len(set(bits)):10}   {error:.3e}", flush=True)
                    for trial, row in enumerate(rows[1:], 1):
                        writer.writerow([schedule, n, method, trial, *row])
    if len(fixed) != 1:
        raise ValueError("Fixed-order mean changed across runs, team sizes or schedules")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", type=Path, metavar="EXE", help="only run correctness checks")
    parser.add_argument("--solution", action="store_true", help="time the supplied solution")
    parser.add_argument("--cpus", type=int, nargs="+", help="one available logical CPU per physical core")
    parser.add_argument("--repeats", type=int, default=20, help="measured rounds per configuration")
    parser.add_argument("--csv", type=Path, default=root / "build/ex32.csv")
    args = parser.parse_args()
    if args.check:
        check(args.check.resolve())
        return
    cpus = args.cpus
    if not cpus or len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
        parser.error("Use --cpus with distinct available CPU IDs")
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    exe = root / "build/release/bin" / ("ex32_solution" if args.solution else "ex32")
    if not exe.is_file():
        parser.error(f"Build release target {exe.name} first")
    benchmark(exe, cpus, args.repeats, args.csv)


if __name__ == "__main__":
    main()
