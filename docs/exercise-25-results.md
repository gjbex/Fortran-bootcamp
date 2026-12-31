# Exercise 25 — OpenMP and Fortran 2023 reductions

**Both GNU Fortran 16.2 and Intel Fortran 2026.3 ran the maximum reduction
on multiple CPU threads.** In this experiment the matched OpenMP solver
had the lower median time in 23 of 24 comparisons. On the largest grid
with eight threads the Intel versions were close, with three wins each.

> **These timings apply only to the tested builds, workload and system.**
> The compiler chooses how to implement `do concurrent`. Compiler version,
> grid dimensions, CPU placement, system load and runtime settings can
> change both the generated code and the ranking.

## Compiler support tested

| Compiler | Observation on Linux x86-64 |
|---|---|
| gfortran 13.4.0 | Rejected the `reduce(max:...)` syntax. CMake skipped the extension. |
| gfortran 15.2.0 | Compiled and passed the isolated scan check. No worker team was reported with the tested build. |
| gfortran 16.2.0 | Passed the checks and generated parallel code with `-std=f2023 -O3 -fopenmp -ftree-parallelize-loops`. |
| ifx 2026.3.0 | Passed the checks and generated parallel code with `-O3 -fiopenmp`. Without OpenMP enabled the compiler warned that it ignored locality information. |

These are tested versions, not minimum version requirements. The
[optional CMake targets](../source-code/exercise-25/concurrent/CMakeLists.txt)
probe the syntax. Only the scan is compiled separately from the
bootcamp's Fortran 2018 settings. GNU's automatic parallelisation flag
without a compile-time thread count is enabled for version 16 and later
on the Fortran variant. See [the earlier automatic parallelisation
experiment](do-concurrent-openmp.md) for background.

## Which times can we compare?

All three programs use double precision, alternate two buffers and scan
the interior after each stencil update. The timer measures the entire
time loop, including the stencil and synchronisation. **These are not
isolated reduction timings.**

* **Persistent** is the [original Exercise 25 solution](../source-code/exercise-25/solution/heat_equation.f90).
  One OpenMP team spans the time loop.
* **OpenMP** uses [a separate parallel loop](../source-code/exercise-25/concurrent/openmp.f90)
  with static row scheduling and a maximum reduction.
* **Concurrent** uses [Fortran 2023](../source-code/exercise-25/concurrent/solution/change_scan.f90)
  with a two-index `do concurrent` loop and `reduce(max:change)`.

Compare the last two columns of times to study the change in scan.
They use the [same stencil and time loop](../source-code/exercise-25/concurrent/heat_equation.f90).
The persistent version gives context for the additional change in team
lifetime and synchronisation.

## Results

Times are medians in milliseconds over six measured rounds. The ratio
divides Concurrent time by OpenMP time. A ratio above one favours OpenMP.
Wins count rounds where Concurrent finished faster than OpenMP.

| Grid | Compiler | Threads | Persistent | OpenMP | Concurrent | Ratio | Wins |
|---|---|---:|---:|---:|---:|---:|---:|
| 257 × 257 | gfortran | 1 | 36.19 | 39.08 | 69.01 | 1.77 | 0/6 |
| 257 × 257 | gfortran | 2 | 18.62 | 20.65 | 88.60 | 4.29 | 0/6 |
| 257 × 257 | gfortran | 4 | 10.35 | 11.69 | 123.42 | 10.56 | 0/6 |
| 257 × 257 | gfortran | 8 | 8.65 | 10.23 | 200.60 | 19.61 | 0/6 |
| 257 × 257 | ifx | 1 | 35.61 | 36.18 | 73.62 | 2.03 | 0/6 |
| 257 × 257 | ifx | 2 | 18.65 | 19.22 | 42.49 | 2.21 | 0/6 |
| 257 × 257 | ifx | 4 | 12.16 | 10.81 | 26.43 | 2.44 | 0/6 |
| 257 × 257 | ifx | 8 | 10.25 | 10.81 | 22.57 | 2.09 | 0/6 |
| 1025 × 1025 | gfortran | 1 | 117.23 | 110.00 | 141.72 | 1.29 | 1/6 |
| 1025 × 1025 | gfortran | 2 | 55.59 | 56.44 | 139.16 | 2.47 | 0/6 |
| 1025 × 1025 | gfortran | 4 | 28.57 | 26.93 | 108.27 | 4.02 | 0/6 |
| 1025 × 1025 | gfortran | 8 | 18.41 | 20.09 | 135.36 | 6.74 | 0/6 |
| 1025 × 1025 | ifx | 1 | 109.68 | 130.10 | 199.20 | 1.53 | 1/6 |
| 1025 × 1025 | ifx | 2 | 57.73 | 51.45 | 103.29 | 2.01 | 0/6 |
| 1025 × 1025 | ifx | 4 | 26.69 | 28.40 | 67.06 | 2.36 | 0/6 |
| 1025 × 1025 | ifx | 8 | 19.28 | 23.36 | 40.35 | 1.73 | 1/6 |
| 2049 × 1537 | gfortran | 1 | 144.22 | 154.64 | 154.80 | 1.00 | 3/6 |
| 2049 × 1537 | gfortran | 2 | 115.88 | 107.58 | 140.48 | 1.31 | 0/6 |
| 2049 × 1537 | gfortran | 4 | 117.69 | 117.04 | 134.96 | 1.15 | 2/6 |
| 2049 × 1537 | gfortran | 8 | 122.48 | 99.36 | 170.05 | 1.71 | 0/6 |
| 2049 × 1537 | ifx | 1 | 180.25 | 142.36 | 213.65 | 1.50 | 0/6 |
| 2049 × 1537 | ifx | 2 | 116.90 | 140.34 | 165.70 | 1.18 | 0/6 |
| 2049 × 1537 | ifx | 4 | 117.13 | 100.23 | 120.84 | 1.21 | 1/6 |
| 2049 × 1537 | ifx | 8 | 101.89 | 108.88 | 107.36 | 0.99 | 3/6 |

### Why did the small GNU case slow down?

GNU's optimisation report identified the **inner loop** for parallelisation.
In the generated scan code a call to `GOMP_parallel` sits inside a loop
over rows. This can start parallel work for each row, even when a row
has just 255 interior points. The explicit OpenMP scan shares all rows
with one parallel loop per update. Repeated team coordination is a
plausible explanation for the 19.61× ratio at eight threads. This does
not imply that the runtime creates new operating-system threads for
every row.

The Intel scan object references `__kmpc_fork_call` and `__kmpc_reduce`.
The [isolated check](exercise-25-concurrent.md#test-for-parallel-execution)
confirmed teams of 2, 4 and 8 for both benchmark compilers. Threading
alone does not ensure a speedup.

### How much did times vary?

On the largest grid at eight threads, Intel's OpenMP times ranged from
92.6 to 119.8 ms and Concurrent from 97.0 to 159.1 ms. The nominal 1.4%
advantage for Concurrent is small relative to that spread. The GNU ranges
were 92.0–131.2 and 139.5–269.3 ms respectively.
Inspect the [432 individual measurements](exercise-25-reductions.csv)
before drawing conclusions from the medians.

## Reproduce the experiment

The test used an Intel Core i7-11800H under WSL2. Each process was pinned
to the first requested logical CPUs, one per physical core. The
[benchmark](../source-code/exercise-25/benchmark.py) sets
`OMP_DYNAMIC=FALSE`, `OMP_PLACES=threads` and `OMP_PROC_BIND=close`.
It shuffles the cases with a fixed seed, discards one warm-up per case
and runs each program separately. Each grid uses a tolerance of `1e-12`
to keep the check active without stopping early.

| Grid | Time step | Checked updates |
|---|---:|---:|
| 257 × 257 | 1e-6 | 500 |
| 1025 × 1025 | 1e-7 | 60 |
| 2049 × 1537 | 5e-8 | 24 |

From the repository root on Linux x86-64, select CPU IDs available to
your process. The optional Intel environment uses a separate build tree.

```sh
pixi install --locked
pixi install --locked -e intel
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex25_reductions
pixi run -e intel cmake -S . -B build/ifx-release -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_Fortran_COMPILER=ifx \
    -DCMAKE_DISABLE_FIND_PACKAGE_MPI=ON -DBUILD_TESTING=OFF
pixi run -e intel cmake --build build/ifx-release --target ex25_reductions
pixi run python source-code/exercise-25/benchmark.py --compilers gfortran ifx \
    --cpus 0 2 4 6 8 10 12 14 --csv build/ex25-reductions.csv
```

For GNU alone, skip the Intel commands and omit `--compilers gfortran ifx`.
The script checks every program and thread count against Python on a
513 × 385 grid after seven steps. It checks the team placement, completed
steps, maximum temperature and final rate before accepting measurements.
All checks passed. The two matched solvers also passed the
[early-stopping tests](../tests/check_stopping.py) with four threads
under each compiler.
