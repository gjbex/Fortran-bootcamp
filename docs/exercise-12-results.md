# Exercise 12 — Three ways to write the same stencil

On the tested system, **the median time for `do concurrent` was within
3% of the explicit loops on all three grids**. Array syntax had the lowest
median on the two larger grids. The timing ranges overlapped for every
grid. These measurements apply to this machine and build. Compiler,
hardware and system load can change both the timings and their ranking.

## Time spent in the time loop

Each entry gives the median in milliseconds followed by the observed
minimum and maximum. The three versions use the same arithmetic, cold
boundaries, allocation swaps and timer.

| Grid | Steps | Time step | Explicit loops | Array syntax | `do concurrent` |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 30,000 | 1e-6 | 13.348 (12.321–14.046) | 13.363 (12.581–19.197) | 13.429 (13.009–16.691) |
| 1025 × 1025 | 20 | 1e-7 | 15.285 (14.182–19.625) | 14.896 (14.268–25.856) | 15.343 (14.497–28.481) |
| 2049 × 1537 | 8 | 5e-8 | 28.755 (25.167–58.919) | 27.496 (24.842–53.759) | 27.902 (24.695–54.031) |

## Throughput and consistency

Throughput counts millions of interior point updates per second, using
the median elapsed time. The last two columns count rounds in which each
alternative took less time than the explicit loops.

| Grid | Explicit loops | Array syntax | `do concurrent` | Array wins | Concurrent wins |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 1,602 | 1,601 | 1,593 | 6/24 | 6/24 |
| 1025 × 1025 | 1,369 | 1,405 | 1,364 | 15/24 | 9/24 |
| 2049 × 1537 | 874 | 914 | 901 | 17/24 | 13/24 |

For the largest grid, `do concurrent` had a lower median than the explicit
loops but won just 13 of 24 rounds. The evidence for a repeatable speed
advantage is weak. Its clearest benefit here is that it makes the
independence of the spatial updates explicit.

## What did the compiler do?

GNU Fortran 16.2 reported vectorising all three stencil implementations
using 16-byte vectors with an unroll factor of two. The diagnostics came
from compiling each numerical module with `-O3 -std=f2018 -fopt-info-vec-optimized`.
Vector instructions can process multiple values on a single thread.

The timing runs were pinned to one logical CPU. To check for threads
separately, we also ran each executable **without pinning** on a
1025 × 1025 grid for 500 steps, sampling the Linux process thread count
roughly every two milliseconds. Every sample showed one thread.
This observation is specific to these builds. A different compiler or
set of options may execute `do concurrent` differently.

## Repeat the experiment

The system was an Intel Core i7-11800H under WSL. All three programs used
the GNU Fortran 16.2 release build with `-O3`. There was one warm-up per
program and grid, followed by 24 rounds covering all six orders four
times. All versions passed the full-field check on a 17 × 41 grid before
timing. Their final maxima agreed within tolerance in every timed round.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex12_baseline ex12_array ex12_solution
taskset -c 2 pixi run python source-code/exercise-12/benchmark.py --solution --repeats 24
```

Choose a logical CPU available to your process or omit `taskset -c 2`
when pinning is unavailable. See [Exercise 12](exercise-12.md) for the
timing boundaries and the three implementations.

See [From `do concurrent` to OpenMP](do-concurrent-openmp.md) for a
separate experiment with automatic CPU threading enabled.
