# Exercise 34 extension — Schedule tiles on a triangular plate

**Optional investigation.** Does an uneven workload favour explicit
tasks? Start with [Exercise 34](exercise-34.md) and the [triangular
region from Exercise 30](exercise-30.md#two-workloads). Change one
decision at a time. Which tiles should the runtime see? How should
it assign those tiles to threads?

## Predict the work

Only points with $x < y$ evolve, where $x$ and $y$ are horizontal and
vertical coordinates on the unit square. The diagonal, the region below
it and the outer edges stay at zero. On the sketch below, each symbol
represents one tile. Read each line from left to right, starting with
the bottom line. The illustration uses square tiles for clarity.

```text
high y    + + + + + + + /
          + + + + + + / .
          + + + + + / . .
          + + + + / . . .
          + + + / . . . .
          + + / . . . . .
          + / . . . . . .
low y     / . . . . . . .
          low x      high x
```

Full tiles (`+`) update their entire interior. Cut tiles (`/`) have
some active points. Empty tiles (`.`) can return immediately.

* **Dense enumeration** puts every tile origin on the list. An empty
  tile still gets a loop iteration or a task. It returns before doing
  any stencil work.
* **Active enumeration** keeps only origins with at least one active
  output point. This includes cut tiles. Each tile row ends as soon
  as the first empty tile is found.

Both lists use the same order, with the horizontal tile index varying
fastest. Both reserve space for the dense list, construct the list
once and reuse it across time groups. Filtering changes the work
assigned to threads even if the scheduling policy stays the same.

| Policy | Assignment |
|---|---|
| `static` | Contiguous blocks of list entries |
| `static,1` | One entry at a time in round-robin order |
| `dynamic,1` | A thread requests the next entry when ready |
| `tasks` | One thread creates one explicit task per entry with `firstprivate` coordinates and weights |

**Prediction.** On a 1025 × 1025 grid there are eight 128-point tile
columns. With eight threads and dense `static,1`, which thread gets
the leftmost tile of every tile row? How many active points will the
rightmost thread see near the bottom of the plate?

## Keep the diagonal cold

Inspect [triangle/main.f90](../source-code/exercise-34/triangle/main.f90).
The one-based grid indices are $i$ and $j$, with $n_x$ columns and
$n_y$ rows including the edges. The strict condition for an interior
point is

$$
(i-1)(n_y-1) < (j-1)(n_x-1).
$$

`last(j)` is the greatest active column in row `j`, or 1 for an empty
row. Integer arithmetic avoids rounding the diagonal into the active
region. The row limit never decreases as the row index increases.
Therefore a tile is empty exactly when its first column is greater
than the limit on its top row.

In `advance_tile`, the first sweep extends two points beyond the owned
rectangle, the second extends one and the third writes only owned
points. All three sweeps clip their upper column bound to `last(j)`.
Scratch arrays are zeroed where the halo could touch a cold boundary.
Masking only the final output would allow intermediate temperatures
on the cold side to influence active neighbours.

The extension uses fixed steps. A group of three ends with an implicit
worksharing barrier or a `taskwait` for all direct tile tasks. One or
two remaining updates use the same ordinary row loop in every version.

## Build and check

The original `ex34` and `ex34_solution` still solve the square problem.
The separate `ex34_triangle` executable uses the normal grid, time-step
and snapshot options. Its defaults are dense enumeration and static
worksharing.

```sh
pixi run configure
pixi run build ex30_solution ex34_triangle
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
opts="--nx 260 --ny 67 --dt 1e-6 --steps 8"
BOOTCAMP_PLATE=triangle OMP_SCHEDULE=static ./build/debug/bin/ex30_solution $opts -o build/rows.txt
EX34_ENUMERATION=active EX34_SCHEDULE=tasks ./build/debug/bin/ex34_triangle $opts -o build/tiles.txt
pixi run compare build/rows.txt build/tiles.txt
pixi run test -R ex34_triangle_fields
```

Try `dense` or `active` for `EX34_ENUMERATION` and any policy in the
table for `EX34_SCHEDULE`. The printed tile count is the number of
entries **per three-step group**. The test compares all eight variants
with Exercise 30 on six cases, including a grid with no active points,
partial tiles, rectangular grids, zero steps and both remainder sizes.
It checks the time metadata and verifies exact zeroes on the cold side.

## Benchmark

On Linux with `taskset`, select one available logical CPU per physical
core. Replace the example CPU IDs after checking the first two commands.
The [driver](../source-code/exercise-34/triangle/benchmark.py) uses
all the listed CPUs in one team. Choose separate CSV paths for each run.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex30_solution ex34_triangle
bench=source-code/exercise-34/triangle/benchmark.py
pixi run python "$bench" --cpus 0 2 4 6 --repeats 6 --csv build/triangle-4.csv
pixi run python "$bench" --cpus 0 2 4 6 8 10 12 14 --repeats 6 --csv build/triangle-8.csv
```

Compare dense and active enumeration at the same policy, then compare
the four policies on each list. Does the fastest strategy depend on
the grid or the team size? Check your predictions against the
[measurements and worked example](exercise-34-triangle-results.md).
