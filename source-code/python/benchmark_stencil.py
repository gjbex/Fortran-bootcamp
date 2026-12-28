"""Compare heat solvers using the wall time reported by Fortran."""

import argparse
import math
import re
import subprocess
import sys
from itertools import permutations
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

from compare import read_field
from heat import solve


def run(executable, options):
    result = subprocess.run([executable, *options], stdout=subprocess.PIPE, text=True, check=True)
    elapsed = re.search(r"elapsed_seconds\s*=\s*(\S+)", result.stdout)
    maximum = re.search(r"maximum\s*=\s*(\S+)", result.stdout)
    if not elapsed or not maximum:
        raise ValueError(f"{executable}: missing timing or maximum")
    return float(elapsed[1]), float(maximum[1])


def check_fields(programs, *, atol=1e-12, rtol=1e-10):
    # A rectangular grid catches swapped bounds that a square grid can hide.
    expected = solve(17, 41, 0.0002, 7)
    with TemporaryDirectory() as directory:
        for program in programs:
            path = Path(directory) / (program.name + ".txt")
            run(program, ["--nx", "17", "--ny", "41", "--dt", "2e-4", "--steps", "7", "-o", str(path)])
            time, field = read_field(path)
            np.testing.assert_allclose(time, 7 * 0.0002, atol=0, rtol=1e-12)
            np.testing.assert_allclose(field, expected, atol=atol, rtol=rtol)


def measure(programs, nx, ny, dt, steps, repeats, *, atol=1e-12, rtol=1e-10):
    options = ["--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", str(steps)]
    samples = {program: [] for program in programs}
    print(f"\n{nx} x {ny}, dt = {dt}, steps = {steps}")
    # Alternate two programs or cycle through all six orders for three.
    orders = list(permutations(programs))
    for trial in range(repeats + 1):
        order = orders[trial % len(orders)]
        results = {program: run(program, options) for program in order}
        reference = results[programs[0]][1]
        for program, (_, maximum) in results.items():
            if not math.isclose(reference, maximum, abs_tol=atol, rel_tol=rtol):
                raise ValueError(f"{program.stem}: final maximum disagrees with baseline")
        if trial == 0:
            continue  # Discard one warm-up per executable and grid.
        for program, (seconds, _) in results.items():
            if not math.isfinite(seconds) or seconds <= 0:
                raise ValueError("Invalid clock interval. Increase the step count.")
            samples[program].append(seconds)

    updates = (nx - 2) * (ny - 2) * steps
    print(f"{'Program':<18} {'Median ms':>10} {'Min ms':>10} {'Max ms':>10} {'Mupdates/s':>12}")
    for program, times in samples.items():
        mid = median(times)
        print(f"{program.stem:<18} {1000*mid:10.3f} {1000*min(times):10.3f} "
              f"{1000*max(times):10.3f} {updates/mid/1e6:12.2f}")
    baseline = samples[programs[0]]
    for program in programs[1:]:
        ratio = median(samples[program]) / median(baseline)
        wins = sum(t < b for t, b in zip(samples[program], baseline))
        print(f"{program.stem} / baseline median time = {ratio:.2f} "
              f"(faster in {wins}/{repeats} rounds)")


def main(exercise, additional=()):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--solution", action="store_true", help="use the supplied solution as candidate")
    parser.add_argument("--repeats", type=int, default=6, help="measured rounds per grid")
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    folder = Path(__file__).resolve().parents[2] / "build" / "release" / "bin"
    names = [exercise + "_baseline", *additional, exercise + "_solution" if args.solution else exercise]
    programs = [folder / (name + (".exe" if sys.platform == "win32" else "")) for name in names]
    for program in programs:
        if not program.is_file():
            parser.error(f"Build the release target {program.stem} first")
    check_fields(programs)
    print(f"All pass the Python field check. One warm-up, {args.repeats} measured rounds per grid.")
    measure(programs, 33, 25, 1e-6, 30000, args.repeats)
    measure(programs, 1025, 1025, 1e-7, 20, args.repeats)
    measure(programs, 2049, 1537, 5e-8, 8, args.repeats)
