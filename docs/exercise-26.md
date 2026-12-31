# Exercise 26 — Fuse the stencil and the maximum reduction

**20 minutes of teaching and 20 minutes of practice.** In
[Exercise 25](exercise-25.md), each thread updated its rows, waited
for the team, then scanned the two grids for the largest change.
Can you compute that change as soon as each new temperature is available?

## Which values do we need?

Consider a single interior point `(i,j)`, where `i` indexes the horizontal
direction and `j` the vertical direction. The stencil reads the old
temperature and its four neighbours from `field`. It writes one value
to `updated`. The point's contribution to the maximum is now available.

```fortran
abs(updated(i, j) - field(i, j))
```

No other thread writes this point, and the old grid remains unchanged
throughout the sweep. The fixed edges contribute zero. This lets us
combine the loops, an optimisation called **loop fusion**.

Why use the stored temperature? Adding a very small increment to the
old temperature can round back to the old value. Taking the absolute
value of the increment alone could then change the stopping decision.

## Your task

Start with the working [skeleton](../source-code/exercise-26/skeleton/heat_equation.f90)
from Exercise 25. Leave [main.f90](../source-code/exercise-26/skeleton/main.f90)
unchanged.

1. Copy `advance_interior` to a new procedure called `advance_checked`.
   Add a scalar `real(real64), intent(inout)` argument named `max_change`.
   Every thread must pass the **same shared variable** from `integrate`.
   OpenMP combines its initial value with the private maxima.
2. Move `reduction(max:max_change)` to the new procedure's OpenMP
   row loop. Keep static scheduling and the first index innermost.
   Immediately after assigning each temperature, update the private
   maximum with the absolute difference above.
3. In `integrate`, select the procedure once per step. Without a
   tolerance, keep calling `advance_interior` and skip the stopping
   check. With a tolerance, call `advance_checked`. In either case,
   read from `even` when the number of completed steps is even and
   from `odd` otherwise.
4. Delete the separate scan, its index declarations and their entries
   in the `private` clause. Keep the existing `single` block and the
   exit test. Check that the maximum starts at zero on **every** step.

The two procedures keep reduction overhead out of fixed-step runs.
The trade-off is that future changes to the stencil must reach both
procedures. Compare the [solution](../source-code/exercise-26/solution/heat_equation.f90)
with your implementation.

### Which barriers remain?

| End of construct | Why the team waits |
|---|---|
| Fused `do` | All rows must be ready and the maximum complete before one thread computes the rate. |
| `single` | Every thread must see the rate and the reset maximum before deciding whether to continue. |

The fused loop removes one of the three barriers per checked step.
Adding `nowait` to the fused loop would introduce a race because
`single` has no entry barrier.

## Build and check

Run these commands from the repository root with Fortran OpenMP enabled.

```sh
pixi run configure
pixi run build ex25_solution ex26 ex26_solution
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
mkdir -p build/ex26
opts="--nx 33 --ny 25 --dt 0.0001 --steps 5000 --tolerance 0.1"
./build/debug/bin/ex25_solution $opts -o build/ex26/separate.txt
./build/debug/bin/ex26 $opts -o build/ex26/fused.txt
pixi run compare build/ex26/separate.txt build/ex26/fused.txt
pixi run python tests/check_stopping.py ./build/debug/bin/ex26
pixi run test -R ex26
```

Both programs should stop after 2,679 updates at simulated time 0.2679
with a maximum rate near 0.09986. The Python script checks your work,
including stops on even and odd updates. The CTest command checks the
supplied solution with and without a tolerance at 1, 2 and 4 threads.
The starter already passes numerical checks. Inspect the checked path
to confirm that it traverses the interior only once per step.

## Benchmark

Use Linux with `taskset`. Choose one available logical CPU per physical
core using the first two commands. Replace the example CPU IDs below.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex25_solution ex26 ex26_solution
pixi run python source-code/exercise-26/benchmark.py --cpus 0 2 4 6 8 10 12 14 --repeats 8
```

The [benchmark](../source-code/exercise-26/benchmark.py) compares your
`ex26` with `ex25_solution`. Add `--solution` to use `ex26_solution`.
It sets `--tolerance 1e-12` to activate the reduction and checks that
both solvers reach the same step limit. Omitting the tolerance would
compare two ordinary stencils.

Read the **Ex25 / Ex26** ratios for equal thread counts. The speedup
column answers a different question, comparing each program with its
own one-thread time. Does fusion help even with one thread? How much
does doubling the team size help on the largest grid?
Compare your observations with [one measured run](exercise-26-results.md).

Could you keep the fused reduction and remove the OpenMP directives?
See [Is do concurrent enough for the heat equation?](do-concurrent-or-openmp.md).

Next, [Exercise 27](exercise-27.md) explores vectorisation within each row.
