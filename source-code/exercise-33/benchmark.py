"""Verify three material fields and time two OpenMP synchronisation patterns."""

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


def run(exe, path, threads, passes, repeats, prefix=None, cpus=None):
    env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE")
    cmd = [exe, path, "--passes", str(passes), "--repeats", str(repeats)]
    if prefix:
        cmd += ["--output", prefix]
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
    times = {"baseline": [], "nowait": []}
    for line in result.stdout.splitlines():
        match = re.fullmatch(r"(baseline|nowait) threads = (\d+), seconds =\s*(\S+)", line)
        if not match or int(match[2]) != threads:
            raise ValueError(f"Unexpected output or team size: {line}")
        seconds = float(match[3])
        if cpus and (not math.isfinite(seconds) or seconds <= 0):
            raise ValueError("Invalid clock interval")
        times[match[1]].append(seconds / passes)
    if any(len(sample) != repeats for sample in times.values()):
        raise ValueError("Incomplete samples")
    return times


def check(exe, work):
    path = work / "input.txt"
    prefix = work / "relative"
    for nx, ny in [(3, 3), (83, 37)]:
        field = solve(nx, ny, 1e-5, 3)
        np.savetxt(path, field, fmt="%.17g", header=f"{nx} {ny} 1e-5 3")
        k = 1 + 0.2 * field
        c = 1 + 0.1 * field
        for threads in (1, 2, 4):
            for passes in (1, 7):
                run(exe, path, threads, passes, 2, prefix)
                for name, expected in (("conductivity", k), ("capacity", c), ("diffusivity", k/c)):
                    output = work / f"relative-{name}.txt"
                    with output.open() as stream:
                        marker, x, y, dt, steps = stream.readline().split()
                    assert (marker, int(x), int(y), float(dt), int(steps)) == ("#", nx, ny, 1e-5, 3)
                    np.testing.assert_allclose(np.loadtxt(output), expected, rtol=1e-12, atol=0, equal_nan=False)
    print("All three fields and snapshot metadata checked.", flush=True)


def benchmark(exe, work, cpus, repeats, output):
    counts = sorted({n for n in (1, 2, 4, 8, len(cpus)) if n <= len(cpus)})
    with output.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["width", "threads", "passes", "round", "baseline_seconds_per_pass", "nowait_seconds_per_pass"])
        for width, passes in [(33, 2000), (257, 150), (1025, 8)]:
            path = work / "plate.txt"
            field = solve(width, width, 1e-7, 10)
            np.savetxt(path, field, fmt="%.17g", header=f"{width} {width} 1e-7 10")
            print(f"{width} x {width}, {passes} passes per batch, microseconds per pass")
            print("Threads  Baseline     Nowait    Ratio    Wins")
            for n in counts:
                times = run(exe, path, n, passes, repeats + 1, cpus=cpus[:n])
                # Discard one warm-up batch per method.
                base, nowait = times["baseline"][1:], times["nowait"][1:]
                wins = sum(b < a for a, b in zip(base, nowait))
                print(f"{n:7} {1e6*median(base):9.3f} {1e6*median(nowait):10.3f}"
                      f" {median(base)/median(nowait):8.3f} {wins:5}/{repeats}", flush=True)
                for trial, (a, b) in enumerate(zip(base, nowait), 1):
                    writer.writerow([width, n, passes, trial, a, b])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", type=Path, metavar="EXE", help="only check the specified executable")
    parser.add_argument("--solution", action="store_true", help="time the supplied solution")
    parser.add_argument("--cpus", type=int, nargs="+", help="one available logical CPU ID per core")
    parser.add_argument("--repeats", type=int, default=10, help="measured batches per method")
    parser.add_argument("--csv", type=Path, default=root / "build/ex33.csv")
    args = parser.parse_args()
    with TemporaryDirectory() as work:
        if args.check:
            check(args.check.resolve(), Path(work))
            return
        cpus = args.cpus
        if not cpus or len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
            parser.error("Use --cpus with distinct available CPU IDs")
        if args.repeats < 1:
            parser.error("--repeats must be positive")
        exe = root / "build/release/bin" / ("ex33_solution" if args.solution else "ex33")
        if not exe.is_file():
            parser.error(f"Build release target {exe.name} first")
        check(exe, Path(work))
        benchmark(exe, Path(work), cpus, args.repeats, args.csv)


if __name__ == "__main__":
    main()
