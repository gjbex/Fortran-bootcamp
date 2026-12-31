# Exercise 29 — Reuse a tile across three time steps

**20 minutes of teaching and 20 minutes of practice.** In
[Exercise 28](exercise-28.md) the stencil ran close to the estimated
bandwidth limit. Can we use each temperature several times while it is
still in cache? In this exercise you will finish a temporally blocked
stencil and time it against [Exercise 27](exercise-27.md).

## Work backwards from the answer

Exercise 27 sweeps the entire plate before starting the next update.
**Temporal blocking** advances a small rectangle of the plate, a tile,
through multiple time steps before moving on. Each thread keeps the
intermediate temperatures in two private arrays. Only the final tile
goes into the shared output grid.

Pick a point on the edge of a tile. Its next temperature depends on
the four neighbouring points and itself. Some neighbours belong to
other tiles. We therefore extend the calculation into a surrounding
strip called a **halo**. The halo shrinks by one layer per update.

Here is a horizontal slice through a four-point tile away from the
physical edges. Each letter stands for a computed or read point.
The same expansion applies vertically.

```text
                         owned
                         |  |
old grid              ffffffffff     read up to three layers out
first scratch grid     aaaaaaaa      compute two extra layers
second scratch grid     bbbbbb       compute one extra layer
new grid                 cccc        write only the owned points
```

The rectangles include a few unnecessary corner points. They keep the
inner loops contiguous and easy to vectorise. Two tiles can calculate
the same intermediate value safely because their scratch arrays are
private. Their final writes must never overlap.

## Read the supplied code

Open [skeleton/heat_equation.f90](../source-code/exercise-29/skeleton/heat_equation.f90).
The [driver](../source-code/exercise-29/skeleton/main.f90) is unchanged.

* `integrate` advances three steps at a time. Three is odd, so a group
  starting in `phi_old` finishes in `phi` and vice versa. The ordinary SIMD
  loop handles one or two leftover steps. With `--tolerance` the solver
  checks every step using Exercise 27's original algorithm. A check only
  after each group could miss the first qualifying step.
* `advance_three` uses `collapse(2)` to distribute pairs of tile origins
  among threads. One implicit barrier at the end of the worksharing
  loop makes the entire output grid ready for the next group.
* `advance_tile` owns horizontal indices `x:last_x` and vertical indices
  `y:last_y`. The last tile in either direction may be short. The
  scratch arrays have explicit lower bounds so that a point has the
  same global indices in all four arrays.

The plate has `nx` columns and `ny` rows, including fixed zero edges.
Only indices `2:nx-1` and `2:ny-1` may be updated. Near an edge the
starter zeroes the scratch arrays and clips the first sweep to this
interior. Artificial tile edges inside the plate must get their actual
neighbour temperatures from the halo.

## Your task

Complete the two marked loops inside `advance_tile`. Start from the
supplied first sweep and keep the stencil expression in the same order.

1. Read from `phi_first` and write to `phi_second`. Expand the owned rectangle
   by **one** point on every side. Use `max` and `min` to clip the bounds
   to the plate interior.
2. Read from `phi_second` and write to `phi`. Compute exactly the
   owned rectangle. Keep `i` innermost and use `!$omp simd` on both
   inner loops. Each thread already owns its tile, so no additional
   OpenMP worksharing is needed.
3. Remove the placeholder `error stop`. Until then, a fixed-step run
   with at least three updates will deliberately stop.

**Predict before testing.** With a 131 × 35 grid and 128 × 32 tiles,
how many points does the bottom-right tile own? Which shared grid
holds the answer after five updates? After six?

## Build and check

From the repository root with Fortran OpenMP enabled, run

```sh
pixi run configure
pixi run build ex27_solution ex29 ex29_solution
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
pixi run python tests/check_tiles.py ./build/debug/bin/ex27_solution ./build/debug/bin/ex29
pixi run test -R ex29
```

The [tile check](../tests/check_tiles.py) compares your full snapshots
and metadata with Exercise 27 for 32 combinations of grid and step
count. It includes a single point, exact tiles, one-point tails and
multiple tiles. CTest checks the [solution](../source-code/exercise-29/solution/heat_equation.f90)
including the unblocked early-stopping path. For the prediction above,
the last tile owns one point. Five updates end in `phi`, six in `phi_old`.

## Benchmark

On Linux with `taskset`, select one available logical CPU per physical
core. Replace the example CPU IDs after inspecting the first two commands.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex27_solution ex29 ex29_solution
pixi run python source-code/exercise-29/benchmark.py --cpus 0 2 4 6 8 10 12 14 --repeats 6
```

The [benchmark](../source-code/exercise-29/benchmark.py) times your
`ex29`. Add `--solution` for the supplied version. An **Ex27 / Ex29**
ratio above one favours blocking. Look for a change in ranking as the
two full grids grow beyond the shared cache. What happens when you
double the number of threads from four to eight?

## Optional extension — Choose a tile size

A full 128 × 32 tile uses scratch arrays of 132 × 36 and 130 × 34
doubles. Together they occupy 73,376 bytes per thread. Try halving
`tile_y`, then doubling it instead. Rebuild, check the solution and
repeat the benchmark each time. Smaller tiles reduce scratch space
but increase the fraction of points computed more than once. Larger
tiles may exceed the useful cache capacity or the thread stack.

Compare your reasoning with the [measurements and halo cost](exercise-29-results.md).

For a systematic comparison, [benchmark 16 tile shapes](exercise-29-tiles.md)
without editing the solution. Compare 32 × 128, 64 × 64 and 128 × 32.
They own the same number of points. Do they take the same time?

Next, [Exercise 30](exercise-30.md) asks how to distribute rows when
some require much more work than others.
