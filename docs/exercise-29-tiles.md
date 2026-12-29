# Exercise 29 — How much does tile shape matter?

**On the 4097 × 4097 grid, 256 × 16 gave the lowest median time of
the 16 shapes tested.** It took 93.763 ms against 111.307 ms for the
original 128 × 32 tile, a 15.8% reduction. It beat the original in
seven of eight rounds. On the 1025 × 1025 grid the original tile was
essentially tied with the fastest blocked variant.

These are measurements from one machine with eight threads, one
compiler and three time steps per tile. The ranking can change with
cache sizes, grid dimensions, thread placement, compiler and system load.
Keep 128 × 32 as a starting point and tune on the target system.

## Read the two tables

Each cell is the median time in milliseconds over eight runs. Rows
give the width along the contiguous Fortran index `i`. Columns give
the height along `j`. Lower is faster. We timed the original dimensions
and the unblocked Exercise 27 solver alongside the other variants.
Use these baselines when comparing shapes within this experiment.

### 1025 × 1025 grid, 60 steps

| Width ↓ / height → | 16 | 32 | 64 | 128 |
|---:|---:|---:|---:|---:|
| 32  | 13.750 | 13.629 | **12.681** | 13.888 |
| 64  | 14.704 | 12.727 | 12.948 | 23.730 |
| 128 | 13.499 | 12.684 | 20.071 | 20.456 |
| 256 | 13.127 | 22.657 | 20.962 | 25.036 |

The two grids together occupy about 16 MiB, within the reported
24 MiB shared L3 cache. Exercise 27 had the lowest median overall
at 12.195 ms. The 32 × 64 and 128 × 32 tiles split their eight
rounds evenly and differed by only 0.003 ms in median time.
All shapes with at least 8,192 owned points took over 20 ms.

### 4097 × 4097 grid, 12 steps

| Width ↓ / height → | 16 | 32 | 64 | 128 |
|---:|---:|---:|---:|---:|
| 32  | 109.843 | 113.365 | 116.937 | 125.591 |
| 64  | 99.040 | 106.665 | 111.560 | 136.773 |
| 128 | 98.201 | 111.307 | 113.837 | 124.558 |
| 256 | **93.763** | 116.569 | 114.667 | 115.338 |

The two grids occupy about 256 MiB. Every width had its lowest
median at height 16. Even the slowest blocked variant beat the
unblocked solver's 274.699 ms median. The best blocked median
corresponds to a 2.93× speedup over Exercise 27.

## Hold the area constant

Each shape below owns 4,096 points. The ranges show the minimum and
maximum measured times on the larger grid. The last column compares
each tile with the original in the same round.

| Tile | Extra updates | Median ms | Range (ms) | Wins vs 128 × 32 |
|---|---:|---:|---:|---:|
| 32 × 128 | 8.0% | 125.591 | 119.161–153.945 | 0/8 |
| 64 × 64 | 6.4% | 111.560 | 100.531–139.654 | 3/8 |
| 128 × 32 | 8.0% | 111.307 | 93.090–136.770 | baseline |
| 256 × 16 | 13.4% | 93.763 | 84.686–108.516 | 7/8 |

For a full tile of width $w$ and height $h$ away from the physical
boundary, the first two sweeps compute $(w+4)(h+4)$ and $(w+2)(h+2)$
points. The final sweep computes $wh$ points. Relative to the $3wh$
useful updates, the extra fraction is

$$
\frac{(w+4)(h+4)+(w+2)(h+2)-2wh}{3wh}.
$$

The square minimises halo work in this group, yet the widest tile
had the lowest median. A wider tile gives the SIMD loop longer
contiguous runs. A shorter tile changes how many rows the thread
visits before reusing data. The 32 × 128 and 128 × 32 tiles even have
identical scratch space and halo counts, so neither quantity alone
explains their difference. The timings cannot isolate cache behaviour,
vectorisation or scheduling effects. The ranges overlap for several
leading shapes. Repeat the sweep before treating one shape as optimal.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` under WSL2 on an Intel
Core i7-11800H. We selected one logical CPU on each of eight physical
cores. Choose IDs available to your process.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex27_solution ex29_tiles
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-29/benchmark_tiles.py --cpus 0 2 4 6 8 10 12 14 --repeats 8
```

The optional `ex29_tiles` build target compiles 16 copies of the
[solution](../source-code/exercise-29/solution/heat_equation.f90) in the
build directory. Only the two compile-time tile dimensions change.
The [benchmark](../source-code/exercise-29/benchmark_tiles.py) uses
all supplied CPUs for each case. It sets `OMP_NUM_THREADS` to the
number of IDs, `OMP_DYNAMIC=FALSE`, `OMP_PLACES=threads` and
`OMP_PROC_BIND=close`. OpenMP assigns tiles statically.

Before timing, the driver checked CPU bindings and compared all 17
fields with Python after eight updates on a 521 × 269 grid. That case
includes partial tiles and two leftover steps. The timed grids used
fixed steps with time increments of 1e-7 and 1e-8 respectively. All
timed maxima agreed within tolerance. The timer covered the complete
time loop, including team creation, halo work and synchronisation,
excluding global allocation, initialisation and file output.

Each grid had one warm-up and eight measured rounds. A random generator
seeded with 29 shuffled program order each round. The driver saves
individual times in seconds to `build/ex29-tiles.csv`. Use `--csv`
to choose another path or inspect the [recorded samples](exercise-29-tiles.csv).

Return to [Exercise 29](exercise-29.md) or the
[original blocking comparison](exercise-29-results.md).
