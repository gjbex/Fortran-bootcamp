# Exercise 30 — Who updates each row?

**20 minutes of teaching and 20 minutes of practice.** Query the OpenMP
runtime, change loop schedules without recompiling and explain why
equal numbers of rows can lead to unequal amounts of work.

## Two workloads

Start from the fixed-step SIMD stencil of [Exercise 27](exercise-27.md).
We set aside blocking and early stopping to isolate row scheduling.
The [driver](../source-code/exercise-30/skeleton/main.f90) reads
`BOOTCAMP_PLATE` before the timer starts.

* `square` (default) uses the [ordinary plate](heat-equation.md). Every
  interior row updates the same number of points.
* `triangle` holds the diagonal and the region below it at zero from
  the initial state onwards. Only interior points with $x < y$ evolve,
  where $x$ and $y$ are horizontal and vertical coordinates on the unit
  square. Both buffers start with zeroes in the inactive region.

The driver precomputes `last(j)`, the last active column in row `j`.
The inner loop covers `2:last(j)`, so a row can have zero updates.
On a 14 × 14 grid there are 12 interior rows. On the triangle they
require 0, 1, 2, …, 11 point updates respectively.

**Predict.** With four threads, assign the first three rows to thread 0,
the next three to thread 1 and so on. How many updates does each thread
perform? Now give consecutive rows to threads 0, 1, 2, 3 in rotation.
Which assignment leaves less work for the busiest thread?

## The OpenMP runtime API

Fortran exposes these functions through the `omp_lib` module.

| Function | What to look for |
|---|---|
| `omp_get_max_threads()` | An upper bound for the next parallel region without a `num_threads` clause, queried here before it starts. |
| `omp_get_num_threads()` | The current team size. Outside a parallel region this returns one. |
| `omp_get_thread_num()` | The calling thread's ID in its team, starting at **zero**. |
| `omp_get_wtime()` | Wall-clock time in seconds. Take both readings on the same thread. |

`OMP_NUM_THREADS` requests a team size. Inspect the actual team inside
the region. The driver already reports the upper bound and elapsed time.

## Catch a missing import

From this exercise onwards, the programs and modules use the Fortran 2018
statement `implicit none (type, external)`. Why add `external`? Consider
this short example with a deliberately missing import.

```fortran
program check_import
    ! use omp_lib, only: omp_set_num_threads
    implicit none

    call omp_set_num_threads(4)
end program check_import
```

Predict what the compiler can check in each of these three cases.

1. With plain `implicit none`, variables need declared types, but the
   compiler can treat the name after `call` as an external subroutine
   with an implicit interface. Even a spelling mistake can compile.
2. Replace the declaration with `implicit none (type, external)`.
   The `type` part keeps the original rule. The `external` part requires
   an explicit interface or an explicit `external` declaration for
   external and dummy procedures. The missing import now causes a
   compile-time error.
3. Uncomment the `use` statement. The module supplies the explicit
   interface, so the compiler can also check the arguments. Declaring
   the name `external` alone would omit that check.

The four runtime queries above are **functions**. Plain `implicit none`
already catches an unknown function whose result type is undeclared.
The subroutine call makes the additional protection easier to see.
The rules apply to contained procedures too, so we state them once
in the enclosing program or module.

Keep this example separate from the solver. Use `OMP_NUM_THREADS` to
control the team size in the scheduling experiment.

## Your task

Edit [skeleton/heat_equation.f90](../source-code/exercise-30/skeleton/heat_equation.f90).
The starter solves the equation but reports placeholder values for
thread IDs and team size. It also hardcodes a static schedule.

1. Import the two missing routines from `omp_lib` with `only`.
2. In `integrate`, have each thread obtain its own ID in the private
   variable `thread`. Why must this assignment be outside `single`?
3. Inside `single`, query the actual team size and store it in `team`.
   Only one thread should write this shared scalar.
4. In `advance`, change the outer loop to `schedule(runtime)`. Leave
   the SIMD loop and the barrier at the end of the row loop intact.

On the last sweep the thread assigned row `j` records its ID in
`owner(j)`. Each element has one writer. After the parallel region,
the driver counts rows and active points per thread. For at most 32
interior rows it also prints IDs in row order, starting at row 2.
This keeps terminal I/O out of the measured loop.

## Choose a schedule

For `schedule(runtime)`, set `OMP_SCHEDULE` before launching the program.
Here a chunk is a group of consecutive rows.

| Setting | How rows reach the threads |
|---|---|
| `static` | Each thread receives at most one approximately equal block. |
| `static,1` | Single rows go to the threads in rotation. |
| `static,8` | Blocks of eight rows go to the threads in rotation. |
| `dynamic,8` | A thread asks for another block of eight when it finishes its current block. |
| `guided,8` | Threads request chunks that generally shrink as work runs out, with a minimum of eight except for the final remainder. |

With `guided,1` the minimum is one row. The first chunk can be much
larger. `OMP_DYNAMIC=false` disables dynamic adjustment of team size.
It still allows a dynamic loop schedule.

## Build and check

From the repository root with Fortran OpenMP enabled, run

```sh
pixi run configure
pixi run build ex30 ex30_solution
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
for schedule in static static,1 dynamic,1 guided,1; do
    echo "$schedule"
    BOOTCAMP_PLATE=triangle OMP_SCHEDULE="$schedule" ./build/debug/bin/ex30 \
        --nx 14 --ny 14 --dt 0.0001 --steps 3
done
pixi run python source-code/exercise-30/benchmark.py --check ./build/debug/bin/ex30
pixi run test -R ex30
```

For the contiguous assignment expect **3, 12, 21, 30** updates.
For `static,1` expect **12, 15, 18, 21**. Both total 66. Repeat the
loop with `BOOTCAMP_PLATE=square`. Each static policy above assigns
36 points to each thread on the square. Dynamic and guided assignments
can change between steps and runs. Do the final temperatures change?

The Python check compares both plate shapes with NumPy and verifies
the row accounting and explicit static chunks. CTest exercises the
[solution](../source-code/exercise-30/solution/heat_equation.f90)
at one, two and four threads.

## Benchmark

Use Linux with `taskset`. Choose one available logical CPU per physical
core, replacing the example IDs below. All listed CPUs form one team.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex30 ex30_solution
pixi run python source-code/exercise-30/benchmark.py --cpus 0 2 4 6
```

Add `--solution` to benchmark the supplied version. The
[driver](../source-code/exercise-30/benchmark.py) sets each policy
itself. Compare schedules **within each shape**. The triangle has
roughly half the active points of the square.

* `Static/time` divides the median time for contiguous static scheduling
  by the policy's median time. Values above one favour the policy.
* `Max/mean` divides the busiest thread's point count by the mean count
  on the final sweep, then takes the median across runs. One indicates
  an equal point count. Measuring time spent waiting would require
  additional instrumentation.

Does the policy with the most even point counts always finish first?
Consider scheduling overhead and reuse of neighbouring rows. Compare
your answer with the [measured results](exercise-30-results.md).

In [Exercise 31](exercise-31.md), the rows are still disjoint but every
thread tries to update the same counter. What could go wrong?
