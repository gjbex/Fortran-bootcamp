# Exercise 10 — Loop order benchmark results

On the largest grid, putting the second index in the inner loop made
the heat solver take **10.38 times as long** as the original loop order.
On the smallest grid, the factor was **1.76**.

> **These measurements apply only to the system and build tested.**
> Your results may differ with the processor, cache sizes, compiler,
> optimisation flags and system load. Use these numbers to interpret
> your own experiment, not as performance targets.

## What changed?

In [Exercise 10](exercise-10.md), both serial programs apply the same
five-point stencil to the same interior points. Only the order of the
two spatial loops in `advance` changes.

| Version | Outer loop | Inner loop | Distance between successive writes |
|---|---|---|---|
| [Contiguous](../source-code/exercise-06/solution/heat_equation.f90) | `j` | `i` | 8 bytes |
| [Strided](../source-code/exercise-10/solution/heat_equation.f90) | `i` | `j` | `8 * nx` bytes |

Fortran stores consecutive values of the first index of `phi_old(i,j)`
next to each other. Each temperature occupies eight bytes and `nx` is
the horizontal point count, including both edges.

## Elapsed time

Times are medians in milliseconds, with the observed minimum and maximum
in parentheses. The slowdown is the strided median divided by the
contiguous median for the same grid.

| Grid | Steps | Time step | Contiguous (ms) | Strided (ms) | Slowdown |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 30,000 | 1e-6 | 13.44 (13.33–26.31) | 23.67 (22.79–29.37) | 1.76× |
| 1025 × 1025 | 20 | 1e-7 | 17.28 (14.10–30.09) | 99.98 (84.29–132.36) | 5.79× |
| 2049 × 1537 | 8 | 5e-8 | 31.98 (25.92–43.71) | 331.80 (327.27–390.78) | 10.38× |

The ranges overlap on the smallest grid. A single run there could easily
give a misleading impression of the difference.

## Throughput and cache capacity

The number of steps varies across grids. To compare throughput, count
one update per interior point per step and divide by the median elapsed
time. Both throughput columns give **millions of updates per second**.

| Grid | Storage for two fields | Contiguous | Strided |
|---|---:|---:|---:|
| 33 × 25 | 13 KiB | 1,592 | 904 |
| 1025 × 1025 | 16 MiB | 1,211 | 209 |
| 2049 × 1537 | 48 MiB | 786 | 76 |

The smallest pair of fields fits in one core's 48 KiB L1 data cache.
The middle pair exceeds its 1.25 MiB L2 cache but fits in the shared
24 MiB L3 cache. The largest pair exceeds even that capacity.

Contiguous traversal uses neighbouring values from a cache line in
quick succession. On the largest grid, successive strided writes are
16,392 bytes apart. By the time the loop returns to an adjacent element,
the cache line may have been evicted.

GNU Fortran reported vectorising both inner loops. The growing penalty
is consistent with poorer spatial locality, but timings alone cannot
separate cache misses, prefetching, address translation and differences
in generated instructions. That would require additional measurements
such as hardware performance counters.

## How the measurements were made

- Intel Core i7-11800H under WSL, with both programs pinned to logical CPU 2.
- GNU Fortran 16.2, release build with `-O3 -fno-loop-interchange`.
  The second flag prevents the compiler from reversing the experiment's
  loop-order change.
- One warm-up per program and grid, followed by six measured pairs.
  The [benchmark script](../source-code/exercise-10/benchmark.py) alternated
  which program ran first.
- Fortran's `system_clock` measured the time loop, including boundary
  writes and array swaps. Startup, initialisation, the final maximum
  and file output were outside the timed interval.
- Both programs passed a full-field comparison against Python on a
  17 × 41 grid after seven steps. The script also checked that the
  final maxima agreed for each timed pair.

## Repeat the experiment

From the repository root, run the following commands in Bash.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex10_baseline ex10_solution
taskset -c 2 pixi run python source-code/exercise-10/benchmark.py --solution
```

On Linux, choose a logical CPU available to your process. If `taskset`
is unavailable, omit `taskset -c 2` and record that the run was unpinned.
