"""Time both Exercise 21 interfaces under four Release configurations per compiler."""

import argparse
import csv
import math
import sys
from pathlib import Path
from statistics import median

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from benchmark_stencil import check_compiler, check_fields, prepare_stack, run


BUILD = Path(__file__).resolve().parents[2] / "build"
GRIDS = [(33, 25, 1e-6, 30000), (1025, 1025, 1e-7, 20), (2049, 1537, 5e-8, 8)]


def executables():
    programs = {}
    for folder, compiler in (("release", "gfortran"), ("ifx-release", "ifx")):
        check_compiler(BUILD / folder, compiler)
        for target, interface in (("baseline", "function"), ("solution", "subroutine")):
            for mode in ("plain", "host", "ipo", "both"):
                suffix = "" if mode == "plain" else "_" + mode
                path = BUILD / folder / "bin" / f"ex21_{target}{suffix}"
                if not path.is_file():
                    raise ValueError(f"Missing {path}. Build ex21_optimisations in {folder}.")
                programs[compiler, interface, mode] = path
    return programs


def orders(keys):
    # Balanced Latin square for an even number of entries. Over a cycle each
    # build occupies each slot once and follows every other build once.
    n = len(keys)
    offsets = [0]
    for k in range(1, n // 2):
        offsets.extend((k, -k))
    offsets.append(n // 2)
    for start in range(n):
        yield [keys[(start + offset) % n] for offset in offsets]


def measure_grid(programs, grid, cycles, writer):
    nx, ny, dt, steps = grid
    options = ["--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", str(steps)]
    samples = {key: [] for key in programs}
    print(f"\n{nx} x {ny}, {steps} steps")
    reference = None
    for cycle in range(cycles + 1):
        schedule = [list(programs)] if cycle == 0 else orders(list(programs))
        for trial, order in enumerate(schedule, 1):
            for position, key in enumerate(order, 1):
                seconds, maximum = run(programs[key], options)
                if reference is None:
                    reference = maximum
                if not math.isclose(maximum, reference, abs_tol=1e-12, rel_tol=1e-10):
                    raise ValueError(f"{key} maximum {maximum} differs from {reference}")
                if not math.isfinite(seconds) or seconds <= 0:
                    raise ValueError(f"{key} invalid time {seconds}")
                if cycle:
                    samples[key].append(seconds)
                    writer.writerow([*grid, cycle, trial, position, *key, seconds])

    print("Compiler  Interface    Mode     Median ms   Min ms   Max ms  Plain / median")
    for (compiler, interface, mode), times in samples.items():
        base = median(samples[compiler, interface, "plain"])
        print(f"{compiler:9} {interface:12} {mode:6} {1000*median(times):10.3f} "
              f"{1000*min(times):8.3f} {1000*max(times):8.3f} {base/median(times):10.3f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cycles", type=int, default=2, help="16 measured rounds per cycle")
    parser.add_argument("--csv", type=Path, default=BUILD / "ex21-optimisations.csv")
    args = parser.parse_args()
    if args.cycles < 1:
        parser.error("--cycles must be positive")
    try:
        prepare_stack()
        programs = executables()
    except (OSError, ValueError) as error:
        parser.error(str(error))
    check_fields(programs.values())
    print("All builds passed the Python field check.")
    with args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["nx", "ny", "dt", "steps", "cycle", "round", "position",
                         "compiler", "interface", "mode", "seconds"])
        for grid in GRIDS:
            measure_grid(programs, grid, args.cycles, writer)
    print(f"Samples written to {args.csv}")


if __name__ == "__main__":
    main()
