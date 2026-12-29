# Exercise 23 — Keep one OpenMP team for the time loop

**20 minutes of teaching and 20 minutes of practice.** Move the parallel
region outside the time loop. Distribute rows among the threads, exchange
the grids exactly once per update and compare the result with
[Exercise 22](exercise-22.md).

## What has to happen once?

Exercise 22 enters a combined `parallel do` for every update. The runtime
can reuse worker threads, but the program still enters and leaves a
parallel region at every step. Can we reduce that overhead by keeping
the team together?

In the starter, [main.f90](../source-code/exercise-23/skeleton/main.f90)
calls `integrate` once. The subroutine receives two allocated arrays
with `intent(inout)`. It updates the shared destination directly and
exchanges the allocations with `move_alloc`. Each thread must see the
same allocations. Calling the old array-valued function independently
from every thread would give each call its own function result.

| Phase | Who executes it? | What must be ready afterwards? |
|---|---|---|
| Time loop | Every thread visits every step in order | All threads encounter the same worksharing constructs |
| Interior stencil | Each thread updates its assigned rows | Every interior value is ready and all threads have finished reading the old grid |
| Cold edges and buffer exchange | One thread | The new field has zero edges and every thread sees the exchanged allocations |

The stencil reads only the old field. This lets us set the new edges
after computing the interior, just before the swap.

## Your task

Edit [skeleton/heat_equation.f90](../source-code/exercise-23/skeleton/heat_equation.f90).
The starter works serially. Only the OpenMP directives are missing.

1. Surround the entire time loop with `!$omp parallel` and
   `!$omp end parallel`. Use `default(none)`. Share the grids, the
   temporary allocation used for swapping, dimensions, weights and
   step count. Give each thread its own `step`, `i` and `j`.
2. Leave the time loop as an ordinary Fortran `do`. If you distributed
   time steps among threads, step two could start before step one
   produced its input.
3. Put `!$omp do schedule(static)` before the outer spatial loop over
   `j`. Close it with `!$omp end do` after the matching `end do`.
   This distributes rows within the existing team. A second
   `parallel do` here would introduce nested parallelism.
4. Surround the four boundary assignments and all three `move_alloc`
   calls with `!$omp single` and `!$omp end single`. Any one thread
   can execute this block. It need not be the same thread on each step.

### Why keep both implicit barriers?

* **At the end of the worksharing loop**, the team waits for every
  row. Without this barrier, a thread could start moving allocations
  while another thread was still using them. There is no entry barrier
  on `single`.
* **At the end of the single region**, the team waits until the
  exchange is complete. Without this barrier, a thread could start the
  next stencil with stale or partially exchanged arrays.

Keep both barriers. Adding `nowait` to either closing directive would
allow a race in this implementation. A `critical` region would also
be wrong for the swap. Every thread would eventually execute it.

## Build and check

Run from the repository root. Start with an odd number of steps to
catch a driver that accidentally returns the wrong buffer.

```sh
pixi run configure
pixi run build ex22_solution ex23
mkdir -p build/ex23
opts="--nx 513 --ny 385 --dt 1e-6 --steps 7"
OMP_NUM_THREADS=4 OMP_DYNAMIC=false ./build/debug/bin/ex22_solution $opts -o build/ex23/previous.txt
OMP_NUM_THREADS=4 OMP_DYNAMIC=false OMP_DISPLAY_AFFINITY=true \
    ./build/debug/bin/ex23 $opts -o build/ex23/persistent.txt
pixi run compare build/ex23/previous.txt build/ex23/persistent.txt
```

With the GNU runtime, expect four affinity lines and a passing comparison.
The serial starter can pass the numerical check, so check the team too.
Try zero and eight steps with both executables. What should happen to
the initial field when the time loop makes no updates?

Compare your [module](../source-code/exercise-23/solution/heat_equation.f90)
and [driver](../source-code/exercise-23/solution/main.f90) with the
solution. Run `pixi run test -R ex23` to test the supplied solver with
1, 2 and 4 threads.

## Benchmark against Exercise 22

Use release builds on Linux with the bootcamp GNU OpenMP runtime and
`taskset`. Choose one available logical CPU per physical core. Replace
the example IDs with those for your machine.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex12_baseline ex22_solution ex23
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-23/benchmark.py --cpus 0 2 4 6 --repeats 8
```

The [benchmark](../source-code/exercise-23/benchmark.py) checks full
fields and multi-thread placement before timing. It uses the same
grids, placement and timing boundaries for both solvers. Read the
output in two ways.

* **Speedup** compares each build with the serial nested-loop solver.
* **Ex22 / Ex23** divides the Exercise 22 median by the Exercise 23
  median at the same thread count. A ratio above one favours the
  persistent region. Check how often it was faster in paired rounds.

Which grid benefits most at four threads? Does the answer change
at eight? Compare your observations with the
[measured results and solution commands](exercise-23-results.md).

Continue with [Exercise 24](exercise-24.md) to remove the shared swap
and its barrier by alternating the roles of the grids.
