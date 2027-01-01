# Modern Fortran capstone — Spatial blocking

**Optional, self-paced, 60–90 minutes.** Start after [Exercise 21](exercise-21.md).
This investigation is outside the teaching schedule. Both parallel tracks
start from the original serial solver. You need no OpenMP or MPI here.

**Can changing the order in which you visit grid points make a time step
faster?** You will implement spatial blocking, check it against Python and
measure when it helps. A correct solver that runs more slowly is a useful
result if you can explain what you measured and what remains uncertain.

## 1. Predict what stays in cache · 10 minutes

The [serial stencil](../source-code/exercise-21/solution/heat_equation.f90)
reads a point and its four neighbours in `phi_old`, then stores one value
in `phi`. As in [Exercise 10](exercise-10.md), varying the first Fortran
index `i` fastest visits consecutive values. A CPU typically fetches a
group of adjacent bytes called a cache line. Using its neighbours soon
afterwards exploits **spatial locality**.

Now follow one input point as the centre row `j` advances. It contributes
to updates in three consecutive rows. The processor can reuse it quickly
if it is still in cache. A full-width sweep may visit many other points
between uses. **Spatial blocking**, also called tiling, shortens that
distance by finishing a small rectangle before moving to the next.
All rectangles still advance by exactly **one** time step.

Let `nx` be the number of grid columns including the edges. With eight
bytes per temperature, three full input rows occupy `3 * nx * 8` bytes.
This is a first estimate of the data you would like to retain. The
destination, other data, cache mapping and hardware prefetching also
affect what stays resident. A large plate can still have short rows.

| Grid (columns × rows) | Three input rows | Both full arrays |
|---|---:|---:|
| 1025 × 1025 | about 24 KiB | about 16 MiB |
| 65537 × 137 | about 1.5 MiB | about 137 MiB |
| 137 × 65537 | about 3.2 KiB | about 137 MiB |

On Linux, use `lscpu -C` to inspect cache sizes. Distinguish the cache
available to one core from the sum across all cores. **Write down a
prediction** for each grid. Which grid should benefit most? What extra
work might tiling introduce?

## 2. Implement one blocked sweep · 25 minutes

Open the [starter module](../source-code/modern-fortran-capstone/skeleton/heat_equation.f90).
The [driver](../source-code/modern-fortran-capstone/skeleton/main.f90) is
the Exercise 21 driver. Leave the time loop, array swap and output alone.
The starter contains a working full-width sweep. GNU Fortran may warn
that the two tile parameters are unused until you finish.

Work in `advance`. CMake supplies `tile_x` and `tile_y`, the maximum tile
width and height, through [an include file](../source-code/modern-fortran-capstone/tile_shape.inc.in).
The default is 128 × 32. Fortran's `include` inserts the two parameter
declarations at the indicated position in the subroutine.

First sketch a smaller problem. Imagine 9 × 5 **interior** points and
4 × 3 tiles. Each letter below marks the output points owned by one tile.
The fixed plate edges are omitted. The first interior column is `i = 2`.

```text
         i increases →
j = 2    A A A A | B B B B | C
j = 3    A A A A | B B B B | C
j = 4    A A A A | B B B B | C
         --------+---------+--
j = 5    D D D D | E E E E | F
j = 6    D D D D | E E E E | F
```

1. Declare integer indices `ii` and `jj` for the first column and row of
   each tile. Declare `last_i` and `last_j` for the inclusive upper bounds.
2. Visit tile rows from bottom to top and tiles in each row from left to
   right. Fortran's third loop parameter is the increment. For example,
   `do ii = 2, nx - 1, tile_x` visits only the starting columns.
3. Clip each upper bound to the last interior point. For a width of four
   starting at column 2, the last column is 5. What happens at column 10
   in the sketch? Use `min` to handle incomplete tiles.
4. Restrict the existing `j` and `i` loops to those bounds. Keep `i`
   innermost and keep the arithmetic unchanged. Write each interior point
   exactly once. Preserve all four boundary assignments.

**Check your reasoning.** When computing the rightmost point of A, read
the neighbour in B from `phi_old`. Only the physical plate edges are
fixed at zero. No tile needs a private copy of its neighbours or a swap.
The driver swaps the arrays once the entire sweep is complete.

## 3. Verify the field · 10 minutes

Run from the [configured repository](building.md) root. The numerical
checks work with the debug build. The timing scripts below require
Linux or WSL with `taskset`.

```sh
pixi run configure
pixi run build spatial spatial_solution
pixi run python tests/check_spatial.py ./build/debug/bin/spatial
pixi run ctest --preset debug -R spatial_blocking
```

The first check exercises your code. CTest checks the supplied solution.
Both compare complete snapshots with Python, including zero steps, odd
and even counts, exact tiles, a one-column strip, a one-row strip and
a one-point corner tile. All physical edges must remain zero.

The unmodified starter passes the numerical checks too. To verify the
traversal, inspect the bounds just before the inner loops with a debugger.
Alternatively, temporarily remove `pure` from `advance` and print the
tile bounds there. For a 259 × 67 grid, expect three starting
columns (2, 130, 258) and three starting rows (2, 34, 66).

```sh
./build/debug/bin/spatial --nx 259 --ny 67 --dt 1e-6 --steps 1
```

Remove any diagnostic output and restore `pure` before timing. Compare
with the [solution module](../source-code/modern-fortran-capstone/solution/heat_equation.f90)
and [driver](../source-code/modern-fortran-capstone/solution/main.f90).

## 4. Vary the grid · 15 minutes

Choose one available logical CPU ID from `taskset -pc $$`. Replace 2
in both experiments if necessary. Keep other work off that core if possible.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_solution spatial spatial_solution
taskset -pc $$
pixi run python source-code/modern-fortran-capstone/benchmark.py --cpu 2
```

The [benchmark](../source-code/modern-fortran-capstone/benchmark.py)
compares your `spatial` executable with `ex21_solution`. Add `--solution`
to benchmark the supplied implementation. Use `--large` to include an
8193 × 8193 grid if you have well over 1 GiB of free memory. Avoid swapping.
The default CSV is `build/spatial-grids.csv`. Use `--csv PATH` to keep
separate runs.

Divide the unblocked median time by the blocked median on the **same grid**.
A ratio above one favours blocking. Compare ranges and counts of paired
wins too. Why might the wide grid and its transpose give different results
even though they use the same amount of storage? Changing the orientation
also changes the number of short inner loops and the cost of the edge writes.

## 5. Vary the tile shape · 15 minutes

Predict whether a 32 × 128 tile or a 512 × 8 tile will be faster. Both own
4,096 points. Which gives longer unit-stride loops? Which crosses more rows?

```sh
pixi run cmake --build --preset release --target spatial_tiles
pixi run python source-code/modern-fortran-capstone/benchmark.py --cpu 2 --tiles
```

This second experiment builds **25 variants of the solution** and times
them alongside Exercise 21 on two grids. The results go to
`build/spatial-tiles.csv`. The [CMake configuration](../source-code/modern-fortran-capstone/CMakeLists.txt)
generates separate include files, leaving your starter untouched.
Each experiment discards one warm-up per case and uses six shuffled
rounds by default. Change the count with `--repeats`.

The fastest of 25 candidates may have had a lucky run. Pick the best
shape on each grid, then retest both with a different shuffle. For example,

```sh
pixi run python source-code/modern-fortran-capstone/benchmark.py \
    --cpu 2 --confirm 32x8 512x16 --seed 73 --repeats 12
```

Replace the example shapes with your choices. Compare the new measurements
in `build/spatial-confirm.csv` with the baseline from that same run.

For an extra check, use the [compiler report guide](compiler-reports.md).
These commands inspect the default tile and the baseline with GNU Fortran.

```sh
mkdir -p build/inspect
pixi run gfortran -O3 -Jbuild/inspect -fopt-info-vec-optimized -S \
    source-code/exercise-21/solution/heat_equation.f90 -o build/inspect/plain.s
pixi run gfortran -O3 -Jbuild/inspect -fopt-info-vec-optimized -S \
    -Ibuild/release/source-code/modern-fortran-capstone/spatial_solution \
    source-code/modern-fortran-capstone/solution/heat_equation.f90 -o build/inspect/blocked.s
```

Look for the inner loop of `advance`. Can a vectorised loop still be slower
after blocking? Consider the number of loop starts, short final tiles and
the distance between consecutive memory accesses when changing rows.

## What would you ship?

Record one prediction, a numerical check, your timings and the implementation
you would keep on your machine. Identify one hypothesis that would need a
profiler to test. Then compare with the [grid measurements](modern-fortran-capstone-results.md)
and [tile sweep](modern-fortran-capstone-tiles.md).

For a different kind of reuse, [Exercise 29](exercise-29.md) advances a
tile through several time steps. That requires handling dependencies
between time levels. This capstone changes only the order within a step.
