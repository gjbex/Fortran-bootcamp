# Exercise 34 — Create one OpenMP task per tile

**20 minutes of teaching and 20 minutes of practice.** Use explicit tasks
to advance the [Exercise 29 tiles](exercise-29.md). Capture each tile's
coordinates at creation time, then decide when the next group of three
steps can safely begin.

## What can execute independently?

Each tile reads a region of the old grid, computes two intermediate
time levels in local arrays and writes its part of the new grid. Tiles
can read overlapping halos. Their final writes are disjoint. The next
three steps need neighbouring results from the preceding group.

Exercise 29 distributed the tile loops with `do collapse(2) schedule(static)`.
Here one thread enumerates the tiles inside `single`. For each tile it
creates a **task**, a unit of work that the OpenMP runtime can execute
immediately or defer. Any thread in the existing team, including the
creator, can execute the task. Creating a task does not create a thread.

### Predict the work

Consider a 260 × 67 grid, including its cold edges. The interior has
258 columns and 65 rows. A full tile owns 128 columns and 32 rows.

| Tile row | Left origin | Middle origin | Right origin |
|---|---|---|---|
| First | (2, 2) | (130, 2) | (258, 2) |
| Second | (2, 34) | (130, 34) | (258, 34) |
| Third | (2, 66) | (130, 66) | (258, 66) |

Suppose the first task starts only after the creator has moved to
column 130. Which column should it use? What could go wrong if it
read the creator's current loop variable?

## Your task

Edit `advance_three` in [skeleton/heat_equation.f90](../source-code/exercise-34/skeleton/heat_equation.f90).
The starter already gives correct answers. One thread currently executes
all the tiles itself. Leave [main.f90](../source-code/exercise-34/skeleton/main.f90)
and the stencil in `advance_tile` unchanged.

1. Immediately before `call advance_tile`, open an `!$omp task` with
   `default(none)`. Use the table below to classify all six arguments.
2. Put `!$omp end task` immediately after the call. Keep both loops
   outside the task so that each iteration creates one task.
3. Place **one** `!$omp taskwait` after both loops, before returning
   from `advance_three`. Add all three directives before running.

| Arguments | Clause | Reason |
|---|---|---|
| `x, y` | `firstprivate` | Each task gets the tile origin at the moment it is created. |
| `rx, ry` | `firstprivate` | Capture the two read-only scalar stencil weights by value. |
| `phi_old, phi` | `shared` | Tasks read one common grid and write disjoint parts of the other. |

`private` alone supplies no initial coordinate values. Making the whole
grids `firstprivate` can copy large arrays for each task and would send
the output to private storage. The two scratch arrays already belong
to each call of `advance_tile`. They need no task clause.

## Why wait here?

The supplied `single` in `integrate` surrounds **all** complete groups
of three steps. Its implicit barrier comes too late to protect the
transition from step 3 to step 6. The creator must finish the previous
group before reversing the input and output grids.

* `taskwait` waits for the current task's previously created direct
  children. Here every tile is a direct child and creates no further
  tasks. Waiting immediately after each creation would serialise the work.
* A team `barrier` inside `single` would be invalid. Only one thread
  enters this block. Other threads can execute tasks while waiting at
  the end of `single`.
* The supplied `end single copyprivate(completed)` passes the creator's
  completed-step count to every thread's private counter. In contrast
  to the per-task capture at creation, this copy happens when the
  `single` block finishes.

With eight requested updates the creator generates two groups of tiles.
All threads then start from six completed steps and share the last two
ordinary SIMD sweeps. With `--tolerance`, Exercise 29's per-step stopping
path remains active throughout and no tile tasks are created.

## Build and check

Run from the repository root with Fortran OpenMP enabled.

```sh
pixi run configure
pixi run build ex29_solution ex34 ex34_solution
mkdir -p build/ex34
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
opts="--nx 260 --ny 67 --dt 1e-6 --steps 8"
./build/debug/bin/ex29_solution $opts -o build/ex34/static.txt
./build/debug/bin/ex34 $opts -o build/ex34/tasks.txt
pixi run compare build/ex34/static.txt build/ex34/tasks.txt
pixi run python tests/check_tiles.py ./build/debug/bin/ex29_solution ./build/debug/bin/ex34
pixi run test -R ex34
```

The [tile check](../tests/check_tiles.py) compares snapshots and metadata
for 32 combinations of grid dimensions and step counts. CTest checks
the [solution](../source-code/exercise-34/solution/heat_equation.f90),
including its early-stopping path. A serial tile loop can pass numerical
checks too.

To observe task execution, temporarily import `omp_get_thread_num` from
`omp_lib` and insert the following inside the task before the call.

```fortran
!$omp critical (trace_tile)
print *, x, y, omp_get_thread_num()
!$omp end critical (trace_tile)
```

Rebuild and run the example with `--steps 3`. Expect each of the nine
origins once. The order and thread IDs may vary. OpenMP does not promise
that every thread will receive a tile. Remove the trace before timing.

## Benchmark

On Linux with `taskset`, select one available logical CPU per physical
core. Replace the example CPU IDs after checking the first two commands.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex29_solution ex34 ex34_solution
pixi run python source-code/exercise-34/benchmark.py --cpus 0 2 4 6 8 10 12 14 --repeats 6 --csv build/ex34.csv
```

The [benchmark](../source-code/exercise-34/benchmark.py) compares your
`ex34` against `ex29_solution`. Add `--solution` to time the supplied
implementation. The **Ex29 / Ex34** ratio compares equal thread counts.
The speedup column compares each version with its own one-thread run.

Does a task per tile help on this fairly uniform workload? Predict how
smaller tiles might affect task creation cost, available parallelism
and halo work. Compare your findings with the [measured results](exercise-34-results.md).

## Optional extension — A triangular plate

What happens when almost half the tiles have no work? Try the
[triangular plate experiment](exercise-34-triangle.md). Compare
static, cyclic and dynamic worksharing with explicit tasks, first
using every tile and then scheduling only tiles with active points.

For independent study, try the [OpenMP capstone](openmp-capstone.md).
How would you distribute the work if each task could solve a whole plate?
