# Exercise 25 — Stop the whole team with a maximum reduction

**20 minutes of teaching and 20 minutes of practice.** Restore the
[Exercise 14 stopping criterion](exercise-14.md) in the persistent
OpenMP solver from [Exercise 24](exercise-24.md). Replace a serial
scan of the grids with an OpenMP reduction. Make sure every thread
leaves the time loop on the same update.

## Predict the stopping step

Let $T^n_{i,j}$ be the temperature at grid point $(i,j)$ after $n$
updates and $\Delta t$ the positive time step. The largest absolute
temperature change $D$ and the corresponding rate $R$ are

$$
D = \max_{i,j}\left|T^{n+1}_{i,j}-T^n_{i,j}\right|,
\qquad R = D/\Delta t.
$$

Stop at the first update for which $R \leq \varepsilon$, where
$\varepsilon$ is the positive value of `--tolerance`. The `--steps`
argument remains an upper limit. Without a tolerance, the program
skips the reduction and runs the requested number of updates.

On a 3 × 3 grid with `--dt 0.03125`, the centre temperature starts
at one and halves on each update. All edges stay at zero.

| Completed updates | Centre temperature | Rate | Latest grid |
|---:|---:|---:|---|
| 0 | 1 | undefined | `phi_old` |
| 1 | 0.5 | 16 | `phi` |
| 2 | 0.25 | 8 | `phi_old` |
| 3 | 0.125 | 4 | `phi` |

With a tolerance of 4 and a limit of 10, which grid should you save?
What would happen if the program kept the largest change seen since
the **start** of the run?

## How a reduction works

The [starter](../source-code/exercise-25/skeleton/heat_equation.f90)
already produces the correct result. After the parallel stencil, one
thread evaluates `maxval(abs(phi_old - phi))` inside `single`. The other
threads wait. Both grids hold adjacent time levels, so the absolute
difference is independent of which one is newer.

A naive parallel loop that updates a shared maximum has a race.
Two threads can read the same old value and overwrite each other's
updates. Use `reduction(max:max_change)` on an OpenMP `do` instead.

* Declare `max_change` shared in the enclosing parallel region.
  During the reduction OpenMP gives each thread a private copy
  initialised to the identity for a maximum.
* Each thread uses the scalar intrinsic `max` to accumulate its
  largest absolute difference. A thread with no rows contributes
  no larger value. This matters for the 3 × 3 example.
* OpenMP combines the private maxima **and the original shared value**.
  Initialise that shared value to zero before the first update and
  reset it after using each result. Zero is a valid starting bound
  because all absolute differences are non-negative.

## Your task

Edit `integrate` in [skeleton/heat_equation.f90](../source-code/exercise-25/skeleton/heat_equation.f90).
The [driver](../source-code/exercise-25/skeleton/main.f90) handles
arguments, reporting and the final buffer selection.

1. Declare `max_change` as `real(real64)` and declare integer indices
   `i` and `j`. Initialise the accumulator, then update the `shared`
   and `private` clauses on the existing parallel region.
2. Inside the tolerance branch, **before** `single`, add a second
   pair of nested loops over the interior. Keep `i` innermost and
   distribute rows with `!$omp do schedule(static) reduction(max:max_change)`.
   Skip the edges because their change is always zero.
3. In the inner loop use `max` and `abs` to update the accumulator
   with the difference at one point. End the worksharing loop with
   `!$omp end do`.
4. In `single`, replace the serial `maxval` expression with one
   division of the reduced maximum by `dt`. Reset `max_change` to
   zero. Retain the assignment to `completed_steps` and the existing
   exit test **after** `!$omp end single`.

### Why all threads must agree

| Synchronisation point | What it guarantees |
|---|---|
| End of the stencil loop | The new grid is complete before comparing the two grids. |
| End of the reduction loop | The thread entering `single` can read the combined maximum. |
| End of `single` | All threads see the same rate and the reset accumulator before deciding whether to continue. |

Keep these implicit barriers. There is no barrier on entry to `single`.
If threads used their local maxima to decide when to exit, some could
leave the loop while others waited for them at the next barrier.

## Build and check

From the repository root, try both even and odd stopping steps.

```sh
pixi run configure
pixi run build ex25 ex14_solution
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
for tol in 8 4; do
    ./build/debug/bin/ex25 --nx 3 --ny 3 --dt 0.03125 --steps 10 --tolerance "$tol"
done
```

Expect stops at steps 2 and 3. Next compare against the serial solver
and repeat the Python checks at several team sizes.

```sh
mkdir -p build/ex25
opts="--nx 33 --ny 25 --dt 0.0001 --steps 5000 --tolerance 0.1"
./build/debug/bin/ex14_solution $opts -o build/ex25/serial.txt
./build/debug/bin/ex25 $opts -o build/ex25/parallel.txt
pixi run compare build/ex25/serial.txt build/ex25/parallel.txt
for threads in 1 2 4; do
    OMP_NUM_THREADS=$threads pixi run python tests/check_stopping.py ./build/debug/bin/ex25
done
```

Expect 2,679 updates, simulated time 0.2679 and a rate near 0.09986.
The saved field comes from `phi` even though the requested limit is
even. With `--steps 0`, save the initial field and omit the rate.
If equality occurs on the last allowed update, report the tolerance
as the stopping reason.

Compare with the [solution module](../source-code/exercise-25/solution/heat_equation.f90)
and [driver](../source-code/exercise-25/solution/main.f90). Run
`pixi run test -R ex25` for the supplied fixed-step and stopping tests.
The serial starter can pass numerical checks too. Review the placement
of your reduction to confirm the threads actually share the scan.

## Optional extension

[Compare OpenMP with a Fortran 2023 reduction](exercise-25-concurrent.md).
Can the compiler distribute the maximum-change scan across threads on
its own? This experiment uses a separate build target and leaves the
Fortran 2018 exercise unchanged.

## Performance question

The separate reduction pass reads both grids again. It also introduces
two synchronisation points relative to Exercise 24. How could you
accumulate the largest change while computing each new temperature?
Consider where the reduction clause would go, how to make its result
available to the team and what work to skip when the user omits
`--tolerance`.

Try this in [Exercise 26](exercise-26.md) and measure the effect of loop fusion.
