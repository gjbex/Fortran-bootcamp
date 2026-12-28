# Exercise 11 — Array syntax and explicit loop timings

**Neither implementation was consistently faster on this system.**
The array version had the lower median on two grids and the explicit
loops had the lower median on the third. The observed time ranges
overlapped on all three grids. Other processors, compilers, build options
and workloads may give different results.

## Measurements

Each cell gives the median time in milliseconds with the minimum and
maximum in parentheses. The ratio divides the array median by the loop
median. Both programs compute the same serial five-point update.

| Grid | Steps | Time step | Explicit loops (ms) | Array syntax (ms) | Ratio |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 30,000 | 1e-6 | 15.03 (13.10–26.57) | 14.24 (13.18–26.01) | 0.95 |
| 1025 × 1025 | 20 | 1e-7 | 17.70 (13.99–40.14) | 18.75 (13.70–45.29) | 1.06 |
| 2049 × 1537 | 8 | 5e-8 | 27.81 (24.16–49.51) | 26.00 (24.25–30.90) | 0.93 |

The number of time steps varies. For comparisons across grids, the
following rates count millions of interior point updates per second.

| Grid | Explicit loops | Array syntax |
|---|---:|---:|
| 33 × 25 | 1,423 | 1,502 |
| 1025 × 1025 | 1,183 | 1,116 |
| 2049 × 1537 | 904 | 967 |

An earlier six-pair run gave ratios of 1.01, 1.08 and 0.95 respectively.
The apparent winner on the smallest grid changed between runs. This is
a useful warning against choosing an implementation based on a small
timing difference.

## What did the compiler do?

GNU Fortran 16.2 reported vectorising both the
[first-index-inner loop](../source-code/exercise-06/solution/heat_equation.f90)
and the [array expression](../source-code/exercise-11/solution/heat_equation.f90)
using 16-byte vectors. With `-O3 -Warray-temporaries -fopt-info-vec-optimized`,
neither stencil produced an array-temporary warning. Inspection of the
compiled `advance` routines showed no calls to allocate or copy a grid.
The generated instructions differed. These observations apply to this
build only.

Both versions have a separate input and output field. The compiler can
therefore evaluate each result directly from the old values. For this
example, choose the form that makes it easiest to check the neighbours
and boundary conditions, then measure again on the intended system.

## Repeat the experiment

The measurements used an Intel Core i7-11800H under WSL, GNU Fortran
16.2 with `-O3` and a single process pinned to logical CPU 2. Each
implementation had one warm-up per grid followed by 20 measured runs
in alternating order. The [exercise](exercise-11.md#measure-both-versions)
describes the timing interval and numerical checks.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex11_baseline ex11_solution
taskset -c 2 pixi run python source-code/exercise-11/benchmark.py --solution --repeats 20
```

Choose a CPU available to your process or omit `taskset -c 2` if CPU
pinning is unavailable.
