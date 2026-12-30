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
        for index, program in enumerate(programs):
            path = Path(directory) / f"{index}-{program.name}.txt"
            run(program, ["--nx", "17", "--ny", "41", "--dt", "2e-4", "--steps", "7", "-o", str(path)])
            time, field = read_field(path)
            np.testing.assert_allclose(time, 7 * 0.0002, atol=0, rtol=1e-12)
            np.testing.assert_allclose(field, expected, atol=atol, rtol=rtol)


def measure(programs, nx, ny, dt, steps, repeats, *, atol=1e-12, rtol=1e-10, labels=None):
    baseline_label = labels[programs[0]] if labels else "baseline"
    if labels is None:
        labels = {program: program.stem for program in programs}
    options = ["--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", str(steps)]
    samples = {program: [] for program in programs}
    print(f"\n{nx} x {ny}, dt = {dt}, steps = {steps}")
    # A full cycle balances each program's position (24 orders for four builds).
    orders = list(permutations(programs))
    for trial in range(repeats + 1):
        order = orders[trial % len(orders)]
        results = {program: run(program, options) for program in order}
        reference = results[programs[0]][1]
        for program, (_, maximum) in results.items():
            if not math.isclose(reference, maximum, abs_tol=atol, rel_tol=rtol):
                raise ValueError(f"{labels[program]}: final maximum disagrees with baseline")
        if trial == 0:
            continue  # Discard one warm-up per executable and grid.
        for program, (seconds, _) in results.items():
            if not math.isfinite(seconds) or seconds <= 0:
                raise ValueError("Invalid clock interval. Increase the step count.")
            samples[program].append(seconds)

    updates = (nx - 2) * (ny - 2) * steps
    print(f"{'Program':<21} {'Median ms':>10} {'Min ms':>10} {'Max ms':>10} {'Mupdates/s':>12}")
    for program, times in samples.items():
        mid = median(times)
        print(f"{labels[program]:<21} {1000*mid:10.3f} {1000*min(times):10.3f} "
              f"{1000*max(times):10.3f} {updates/mid/1e6:12.2f}")
    if len(programs) == 4:
        # Compare interfaces within each compiler, then compilers within each interface.
        pairs = [(0, 1), (2, 3), (0, 2), (1, 3)]
    else:
        pairs = [(0, index) for index in range(1, len(programs))]
    for base, candidate in pairs:
        program = programs[candidate]
        baseline = samples[programs[base]]
        reference_label = labels[programs[base]] if base else baseline_label
        ratio = median(samples[program]) / median(baseline)
        wins = sum(t < b for t, b in zip(samples[program], baseline))
        print(f"{labels[program]} / {reference_label} median time = {ratio:.3f} "
              f"({labels[program]} faster in {wins}/{repeats} rounds)")


def prepare_stack():
    """Allow space for the array function result in Linux child processes."""
    import resource

    soft, hard = resource.getrlimit(resource.RLIMIT_STACK)
    needed = 128 * 1024**2
    if soft != resource.RLIM_INFINITY and soft < needed:
        if hard != resource.RLIM_INFINITY and hard < needed:
            raise ValueError("The compiler benchmark needs a stack limit of at least 128 MiB")
        resource.setrlimit(resource.RLIMIT_STACK, (needed, hard))
        print("Raised the stack limit to 128 MiB for all builds.")


def check_compiler(folder, compiler):
    """Check the build labels before attributing times to different compilers."""
    cache = (folder / "CMakeCache.txt").read_text()
    if not re.search(r"^CMAKE_BUILD_TYPE:\w+=Release$", cache, re.MULTILINE):
        raise ValueError(f"{folder} is not a Release build")
    match = re.search(r"^CMAKE_Fortran_COMPILER:\w+=(.+)$", cache, re.MULTILINE)
    if not match or compiler not in Path(match[1]).stem:
        raise ValueError(f"Expected {compiler} in {folder}/CMakeCache.txt")
    print(f"{compiler}: {match[1]}")


def main(exercise, additional=()):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--solution", action="store_true", help="use the supplied solution as candidate")
    if exercise == "ex10":
        mode.add_argument("--builds", action="store_true",
                          help="compare Release and Debug builds of the contiguous baseline")
    if exercise in ("ex10", "ex21"):
        mode.add_argument("--compilers", action="store_true",
                          help="compare gfortran and ifx Release builds using supplied sources")
    parser.add_argument("--repeats", type=int, help="measured rounds per grid (one full cycle for four builds)")
    args = parser.parse_args()
    if args.repeats is None:
        args.repeats = 24 if exercise == "ex21" and args.compilers else 6
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    build = Path(__file__).resolve().parents[2] / "build"
    suffix = ".exe" if sys.platform == "win32" else ""
    labels = None
    if getattr(args, "compilers", False):
        labels = {}
        try:
            if sys.platform == "linux":
                prepare_stack()
            for preset, compiler in (("release", "gfortran"), ("ifx-release", "ifx")):
                check_compiler(build / preset, compiler)
                folder = build / preset / "bin"
                if exercise == "ex21":
                    labels[folder / ("ex21_baseline" + suffix)] = compiler + " function"
                    labels[folder / ("ex21_solution" + suffix)] = compiler + " subroutine"
                else:
                    labels[folder / ("ex10_baseline" + suffix)] = compiler
        except (OSError, ValueError) as error:
            parser.error(str(error))
        programs = list(labels)
        if exercise == "ex21" and args.repeats % 24:
            print("Use --repeats 24 for a complete cycle of execution orders.")
    elif exercise == "ex10" and args.builds:
        programs = [build / preset / "bin" / ("ex10_baseline" + suffix) for preset in ("release", "debug")]
        labels = dict(zip(programs, ("Release", "Debug")))
    else:
        names = [exercise + "_baseline", *additional, exercise + "_solution" if args.solution else exercise]
        programs = [build / "release" / "bin" / (name + suffix) for name in names]
    for program in programs:
        if not program.is_file():
            parser.error(f"Build the {program.parents[1].name} target {program.stem} first")
    check_fields(programs)
    print(f"All pass the Python field check. One warm-up, {args.repeats} measured rounds per grid.")
    measure(programs, 33, 25, 1e-6, 30000, args.repeats, labels=labels)
    measure(programs, 1025, 1025, 1e-7, 20, args.repeats, labels=labels)
    measure(programs, 2049, 1537, 5e-8, 8, args.repeats, labels=labels)
