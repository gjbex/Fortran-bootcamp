# Exercise 10 warm-up — Debug versus Release

How much can the build change the time to solve the same problem?
Before the [loop-order experiment](exercise-10.md), run the **same**
`ex10_baseline` executable target from two build directories. Predict
whether the temperatures will change and which build will finish first.

## Run the experiment

From the repository root, build both presets with the same compiler.

```sh
pixi run cmake --preset debug
pixi run cmake --build --preset debug --target ex10_baseline
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex10_baseline
pixi run python source-code/exercise-10/benchmark.py --builds
```

Both builds use the serial [five-point stencil](../source-code/exercise-06/solution/heat_equation.f90)
with the first index in the inner loop. The [driver](../source-code/exercise-10/solution/main.f90)
times the time-stepping loop with `system_clock`, including boundary
assignments and buffer swaps. Startup, initialisation, the final maximum
and snapshot output are outside the timer.

The [benchmark](../source-code/python/benchmark_stencil.py) first checks
each build's full field against Python on a 17 × 41 grid after seven steps.
For each timed grid, it discards one warm-up per build, measures six pairs
in alternating order and checks the final maxima. Use `--repeats 10` for
a longer run. Compare builds within each row because the workloads differ
between rows.

## Measurements on one machine

**Release took less time in all 18 pairs.** The speedup is the median
Debug time divided by the median Release time. Times are milliseconds
with the minimum and maximum in parentheses.

| Grid | Steps | Time step | Debug (ms) | Release (ms) | Speedup |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 30,000 | 1e-6 | 510.370 (490.278–535.087) | 25.579 (18.869–32.093) | 19.95× |
| 1025 × 1025 | 20 | 1e-7 | 488.585 (468.853–506.459) | 30.015 (24.041–34.113) | 16.28× |
| 2049 × 1537 | 8 | 5e-8 | 573.719 (562.370–659.094) | 40.503 (35.833–42.256) | 14.16× |

> **These timings apply only to the tested system and build.** Processor,
> compiler, power management, virtualisation and competing workloads can
> change both absolute times and speedups. The spread on the smallest
> grid is a good reason to measure more than once.

The test used an Intel Core i7-11800H under WSL2, GNU Fortran 16.2.0
from Pixi and one serial process at a time. The measured run pinned the
benchmark and its children to logical CPU 2 using Linux `taskset`.

```sh
pixi run taskset -c 2 python source-code/exercise-10/benchmark.py --builds
```

## What can we conclude?

Both builds used `-fno-loop-interchange`. The [project settings](../cmake/CompilerOptions.cmake)
and CMake presets produced these differences on this machine.

| Build | Relevant GNU Fortran options |
|---|---|
| Debug | `-O0 -g -fcheck=all -fbacktrace -ffpe-trap=invalid,zero,overflow` |
| Release | `-O3` |

Debug checks can catch invalid subscripts while you develop the stencil.
Release gives the compiler more freedom to optimise the loops, including
vectorisation. These measurements combine several changes. They cannot
tell us how much time bounds checking alone costs or whether vectorisation
explains the speedup.

**Discussion.** Suppose a student times the contiguous loop in Debug
and the strided loop in Release. Could the strided loop appear faster?
How would you design a fair test of loop order?
