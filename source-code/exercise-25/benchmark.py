"""Compare the Exercise 25 persistent team with two matched, separate-region solvers."""

import argparse
import csv
import math
import os
import random
import sys
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import numpy as np

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "source-code" / "exercise-12"))
from benchmark_auto import run
from benchmark_stencil import check_compiler
from compare import read_field
from heat import solve


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compilers", nargs="+", choices=["gfortran", "ifx"], default=["gfortran"])
    parser.add_argument("--cpus", type=int, nargs="+", required=True, help="one CPU per physical core")
    parser.add_argument("--repeats", type=int, default=6)
    parser.add_argument("--csv", type=Path, default=root / "build" / "ex25-reductions.csv")
    args = parser.parse_args()
    if args.repeats < 1 or len(set(args.compilers)) != len(args.compilers):
        parser.error("Choose positive repeats and distinct compilers")
    cpus = args.cpus
    if len(set(cpus)) != len(cpus) or not set(cpus) <= os.sched_getaffinity(0):
        parser.error("Choose distinct available CPUs")

    targets = {"persistent": "ex25_solution", "openmp": "ex25_openmp", "concurrent": "ex25_concurrent_solution"}
    counts = sorted({n for n in (1, 2, 4, 8, len(cpus)) if n <= len(cpus)})
    programs = {}
    for compiler in args.compilers:
        build = root / "build" / ("release" if compiler == "gfortran" else "ifx-release")
        check_compiler(build, compiler)
        for label, target in targets.items():
            for n in counts:
                programs[compiler, label, n] = (build / "bin" / target, n)

    tolerance = 1e-12
    check = (513, 385, 1e-6, 7)
    reference = solve(*check)
    with TemporaryDirectory() as work:
        for case in programs.values():
            path = Path(work) / "field.txt"
            run(case, cpus, check, path, tolerance)
            time, field = read_field(path)
            np.testing.assert_allclose(time, check[2] * check[3], rtol=1e-12, atol=0)
            np.testing.assert_allclose(field, reference, rtol=1e-10, atol=1e-12)
    print("All field checks passed.")

    grids = [(257, 257, 1e-6, 500), (1025, 1025, 1e-7, 60), (2049, 1537, 5e-8, 24)]
    rng = random.Random(25)
    with args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["nx", "ny", "dt", "steps", "compiler", "variant", "threads", "round", "seconds"])
        for grid in grids:
            print(f"\n{grid[0]} x {grid[1]}, {grid[3]} steps")
            samples = {key: [] for key in programs}
            # Shuffle all compiler, implementation and thread combinations together.
            for trial in range(args.repeats + 1):
                order = list(programs)
                rng.shuffle(order)
                results = {key: run(programs[key], cpus, grid, tolerance=tolerance) for key in order}
                _, peak, rate = results[next(iter(programs))]
                for key, (seconds, maximum, final_rate) in results.items():
                    if not (math.isclose(maximum, peak, rel_tol=1e-10, abs_tol=1e-12)
                            and math.isclose(final_rate, rate, rel_tol=1e-8, abs_tol=1e-12)):
                        raise ValueError(f"{key} maximum or rate disagrees with baseline")
                    if trial:
                        samples[key].append(seconds)
                        writer.writerow([*grid, *key, trial, seconds])
            print("Compiler  Threads  Persistent ms   OpenMP ms  Concurrent ms  Concurrent / OpenMP")
            for compiler in args.compilers:
                for n in counts:
                    p, o, c = [1000 * median(samples[compiler, label, n]) for label in targets]
                    print(f"{compiler:9} {n:7} {p:14.3f} {o:11.3f} {c:14.3f} {c/o:20.3f}")


if __name__ == "__main__":
    main()
