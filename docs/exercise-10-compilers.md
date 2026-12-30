# Exercise 10 extension — GNU and Intel Fortran Release builds

How much does the compiler affect a fixed workload? Build the same serial
`ex10_baseline` target with `gfortran` and `ifx`. Keep the first index
innermost in both builds. Predict how the ratio will change as the grid
grows, then compare your results with the measurements below.

## Reproduce the comparison

Run from the repository root on Linux x86-64, including WSL2. The optional
`intel` Pixi environment installs Intel Fortran and its runtime separately
from the default GNU environment. Use distinct build directories because
CMake caches the compiler and the two compilers generate different module files.

```sh
pixi install --locked
pixi install --locked -e intel
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex10_baseline
pixi run -e intel cmake -S . -B build/ifx-release -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_Fortran_COMPILER=ifx \
    -DCMAKE_DISABLE_FIND_PACKAGE_MPI=ON -DBUILD_TESTING=OFF
pixi run -e intel cmake --build build/ifx-release --target ex10_baseline
pixi run python source-code/exercise-10/benchmark.py --compilers --repeats 10
```

The Intel build only needs the serial solver, so we skip MPI discovery
and CTest configuration there. The [benchmark driver](../source-code/python/benchmark_stencil.py)
checks the compiler names and build types in both CMake caches. If a
directory was configured with a different compiler, reconfigure that
directory with `--fresh`.

## What is timed?

The [serial driver](../source-code/exercise-10/solution/main.f90) calls the
same [array-valued stencil function](../source-code/exercise-06/solution/heat_equation.f90)
in both builds. Its wall-clock timer covers the updates, boundary assignments
and allocation swaps. It excludes process startup, initialisation, the final
maximum and snapshot I/O.

Before timing, the script checks both complete fields against Python after
seven steps on a 17 × 41 grid. For each timed grid it discards one warm-up
per compiler, alternates which executable runs first and compares the
reported maxima in each pair. The table uses ten measured pairs per grid.

## Results on one machine

**GNU Fortran had the shorter time in all 30 pairs.** Times are medians
in milliseconds, with the observed minimum and maximum in parentheses.
The ratio divides the Intel median by the GNU median for that grid.

| Grid | Steps | Time step | gfortran (ms) | ifx (ms) | ifx / gfortran |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 30,000 | 1e-6 | 22.291 (18.461–32.634) | 30.763 (27.338–48.932) | 1.38× |
| 1025 × 1025 | 20 | 1e-7 | 26.393 (22.363–39.004) | 59.089 (52.753–85.296) | 2.24× |
| 2049 × 1537 | 8 | 5e-8 | 39.123 (35.722–42.982) | 88.244 (70.412–104.612) | 2.26× |

> **These results apply only to this solver, system and pair of builds.**
> Compiler versions, optimisation settings, processor, memory hierarchy,
> virtualisation and system load can change the ranking. Compare timings
> from the same run, including when revisiting the [Debug experiment](exercise-10-builds.md).

The system was an Intel Core i7-11800H running Linux under WSL2.
GNU Fortran 16.2.0 and Intel Fortran 2026.3.0 both used `-O3`. The GNU
target also used `-fno-loop-interchange` from the [loop-order exercise](exercise-10.md).
The Intel target used its usual Release loop optimisations. The comparison
therefore includes compiler defaults and the project's compiler-specific
flags. No architecture-specific tuning flags were added.

The measured run pinned both executables to logical CPU 2. Choose a CPU
available to your job or omit `taskset`.

```sh
pixi run taskset -c 2 python source-code/exercise-10/benchmark.py --compilers --repeats 10
```

## Why does the stack limit matter?

The Intel executable passed the small field check but crashed on the
1025 × 1025 case with an 8 MiB stack limit. Increasing the limit resolved
the failure. A single double-precision array of that shape already occupies
slightly more than 8 MiB. The failure is consistent with a large temporary
on the stack. Timings alone cannot establish where the compiler stored
the function result or how many copies it made.

On Linux, `--compilers` raises the benchmark process's soft stack limit
to 128 MiB if it is lower. Both executables inherit that limit. The parent
shell and system settings stay unchanged. A lower hard limit prevents
this adjustment.

**Follow-up question.** Would the gap persist if the caller supplied the
output buffer? [Exercise 21](exercise-21.md) changes that part of the
implementation. See the [four-way benchmark and generated code](exercise-21-compilers.md)
for measurements of both interfaces with each compiler.
