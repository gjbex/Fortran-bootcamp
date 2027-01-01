# Exercise 24 — Alternate the grids on odd and even steps

**20 minutes of teaching and 20 minutes of practice.** Keep the
[Exercise 23](exercise-23.md) OpenMP team for the entire time loop.
Remove the `single` block and its barrier by choosing the input and
output arrays from the number of completed updates.

## Which grid holds the current field?

Call the two allocations `phi_old` and `phi`. The initial temperature is
the result of zero updates, so it belongs in `phi_old`. The driver sets
`phi` to zero before timing. Both grids now have cold edges. As the
stencil writes only interior points, those edges stay cold.

| Completed before the update | Read from | Write to | Completed afterwards |
|---:|---|---|---:|
| 0 | `phi_old` | `phi` | 1 |
| 1 | `phi` | `phi_old` | 2 |
| 2 | `phi_old` | `phi` | 3 |
| 3 | `phi` | `phi_old` | 4 |

The driver keeps even steps in `phi_old` and odd steps in `phi`.
Inside `advance_interior`, the dummy arguments always mean input
(`phi_old`) and output (`phi`). For the second update the driver passes
`phi` first and `phi_old` second. The allocations never move.
Exercise 23 already avoided copying grid data with `move_alloc`.
Here we also avoid changing shared allocation descriptors and waiting
for one thread to finish the exchange.

## Your task

The starter compiles, but it always reads from `phi_old` and always reports
`phi_old`. It therefore reports the initial state even after several updates.

1. In [skeleton/heat_equation.f90](../source-code/exercise-24/skeleton/heat_equation.f90),
   wrap the ordinary time loop in one `parallel` region. Use
   `default(none)`, a private `completed` counter and shared grids,
   weights and step count. Every thread visits every time step.
2. Use `mod(completed, 2)` to select the direction in the table.
   Call the same `advance_interior` procedure in both branches, reversing
   its first two arguments. Keep the decision outside the spatial loops.
3. In `advance_interior`, distribute the outer row loop using
   `!$omp do schedule(static)` and `!$omp end do`. The procedure uses
   the team that called it. Its local indices are private to each call.
4. In [skeleton/main.f90](../source-code/exercise-24/skeleton/main.f90),
   select the array for `report` using the total number of updates,
   `params%steps`. Handle zero steps too. Pass the chosen grid directly
   so the snapshot and maximum use the same field without a final copy.

Why is the destination declared `intent(inout)`? This procedure only
defines the interior. With `intent(out)` the caller could no longer
rely on the edge values defined before the time loop. The supplied
`contiguous` dummy arguments receive whole allocated arrays.

## Which barrier remains?

All threads encounter the same worksharing loop in the same order.
The implicit barrier at `end do` makes every new row available before
the next update. Even with a static schedule, the first row owned by
one thread can need the last row computed by another. Adding `nowait`
would allow a thread to read a neighbour too early or overwrite a value
still in use. Keep this barrier. The parallel region also synchronises
once when it ends.

## Build and check

Run from the repository root. Check both parities against the
Exercise 23 solution. An even-only test could miss a program that
always reports the first array.

```sh
pixi run configure
pixi run build ex23_solution ex24
mkdir -p build/ex24
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
for n in 0 1 2 7 8; do
    opts="--nx 513 --ny 385 --dt 1e-6 --steps $n"
    ./build/debug/bin/ex23_solution $opts -o build/ex24/previous.txt
    ./build/debug/bin/ex24 $opts -o build/ex24/alternating.txt
    pixi run compare build/ex24/previous.txt build/ex24/alternating.txt
done
```

Check your [driver](../source-code/exercise-24/solution/main.f90) and
[module](../source-code/exercise-24/solution/heat_equation.f90) against
the solution. Run `pixi run test -R ex24` to check the supplied program
at 1, 2 and 4 threads.

## Benchmark against Exercise 23

Use release builds on Linux with the bootcamp GNU OpenMP runtime and
`taskset`. Choose one available logical CPU per physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_solution ex23_solution ex24
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-24/benchmark.py --cpus 0 2 4 6 --repeats 8
```

Replace the example IDs with those for your machine. The
[benchmark](../source-code/exercise-24/benchmark.py) checks full fields
against Python and verifies multi-thread placement before timing.
The speedup column compares each implementation with the serial
nested-loop solver. **Ex23 / Ex24** compares the median times at equal
thread counts. A ratio above one favours alternating grids.

Predict which grid should benefit most from eliminating one barrier
per step. Check both the ratio and the number of paired rounds won.
Compare your findings with the [sample results and solution commands](exercise-24-results.md).

What would change if the outer temperatures varied with time? Each
destination would need its new boundary values before becoming the
source. The one-time initialisation here depends on fixed edges.

In [Exercise 25](exercise-25.md), use a maximum reduction to decide
when the whole team should stop.
