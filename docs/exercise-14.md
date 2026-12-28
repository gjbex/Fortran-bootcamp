# Exercise 14 — Stop when the plate changes slowly

**20 minutes of teaching and 20 minutes of practice.** Return to the
[Exercise 9 solver](exercise-09.md) and use a reduction from
[Exercise 13](exercise-13.md) to decide when to leave the time loop.

## What should we measure?

Let $T^n_{i,j}$ be the temperature at grid point $(i,j)$ after $n$ updates.
The indices $i$ and $j$ range over all x and y points, including the fixed
edges. For a time step $\Delta t$ (`--dt`), compute the largest absolute
rate of change $R$ over the most recent update.

$$
R = \frac{\max_{i,j} |T^{n+1}_{i,j} - T^n_{i,j}|}{\Delta t}
$$

Stop at the first update for which $R \leq \varepsilon$, where
$\varepsilon$ (`--tolerance`) is a positive, finite number in temperature
units per unit time. Keep `--steps` as an upper limit. Without a tolerance,
run the fixed number of updates as before.

Why take the absolute value **before** the maximum? On a cooling plate
all interior changes can be negative, while the edges change by zero.
A signed maximum would then report zero. Subtracting the two peak
temperatures can also miss a faster change elsewhere. Dividing by the
time step keeps a smaller step from looking like slower cooling simply
because less time has elapsed.

## Predict the stopping step

Try a 3 × 3 grid with `--dt 0.03125`. The only interior point starts
at 1. Its four neighbours stay at zero and the stencil halves its
temperature each time. With `--tolerance 4 --steps 10`, which field
should the program save?

| Completed updates | Centre temperature | Maximum absolute rate |
| ---: | ---: | ---: |
| 0 | 1 | undefined |
| 1 | 0.5 | 16 |
| 2 | 0.25 | 8 |
| 3 | 0.125 | 4 |

Equality counts. The snapshot should contain 0.125 at the centre and
3 in the step-count field of the header. The simulated time is 0.09375.

## Your task

Edit [the starter](../source-code/exercise-14/skeleton/main.f90). It
already advances the field and counts completed updates. The supplied
[parser](../source-code/command_line/README.md) returns zero when
`--tolerance` is absent.

1. Declare `max_rate` with the same real kind as `tolerance`.
2. After `advance`, if the tolerance is positive, use array subtraction,
   elemental `abs` and `maxval` to compute the rate. Assign the result of
   the comparison to `converged`, a `logical` variable initially set to
   `.false.`.
3. Exchange the allocations and increment `completed_steps` **before** using
   `if (converged) exit`. An earlier exit would save the old field.
   If the criterion is first met on the last allowed update, report
   `stop = tolerance`.
4. Print the rate with `print '(a,g0)', 'max_rate = ', max_rate` only
   when a tolerance was requested and at least one update was made.
   With `--steps 0`, save the initial field and report the step limit
   when a tolerance was supplied.

## Build and check

From the repository root, try the hand calculation first.

```sh
pixi run build ex14
./build/debug/bin/ex14 --nx 3 --ny 3 --dt 0.03125 --steps 10 --tolerance 4
```

Now compare your program with the Python reference on a rectangular grid.

```sh
mkdir -p build/ex14
opts="--nx 33 --ny 25 --dt 0.0001 --steps 5000 --tolerance 0.1"
./build/debug/bin/ex14 $opts -o build/ex14/field.txt
pixi run solve $opts -o build/ex14/reference.txt
pixi run compare build/ex14/reference.txt build/ex14/field.txt
pixi run python tests/check_stopping.py ./build/debug/bin/ex14
```

Expect 2,679 updates, a final time of 0.2679 and a rate near 0.09986.
Try lowering the cap to 100. What changes in the snapshot header?
When comparing different implementations, check the stopping step first.
Rounding near the threshold can move the crossing by one update.

Compare with the [solution](../source-code/exercise-14/solution/main.f90).
Run `pixi run test -R ex14` to check the supplied solution.

## Discussion

A small rate measures slow change in the discrete solution. It gives
no direct bound on the error relative to the steady state. With a very
small time step, rounding can even hide an update.

The reduction reads both grids again and the compiler may create array
temporaries. Skipping it in fixed-step mode avoids that cost. In a future
MPI version, why must every rank use the same global maximum before
deciding to leave the loop?

Continue with [Exercise 15 — Single or double precision?](exercise-15.md).
