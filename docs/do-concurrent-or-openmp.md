# Is `do concurrent` enough for the heat equation?

**For a rectangular plate on one shared-memory machine, start with
`do concurrent`.** If the solver checks for convergence at every step,
benchmark that version before deciding. On our system, explicit OpenMP
cut the time for one GNU Fortran workload from 120 ms to 8 ms. With
Intel Fortran on the largest grid, the two approaches took about 120 ms
each. The choice depends on the compiler, loop structure and workload.

## What does the solver need?

Within one time step, each interior point reads the old field and writes
one distinct element of the new field. The boundaries stay cold in both
arrays. Alternating the arrays requires only a test for odd and even steps.
The time loop remains sequential because each step needs its predecessor's
results.

The stopping criterion adds one shared result, the largest absolute
temperature change. Divide it by the time step to obtain the maximum
rate of change. Fortran 2023 lets us compute that maximum while the
new temperature is still available. Here is the row-based version of
the [Exercise 26 kernel](../source-code/exercise-26/solution/heat_equation.f90).

```fortran
max_change = 0.0_real64
do concurrent (j = 2:size(phi_old, 2)-1) local(i) reduce(max:max_change)
    do i = 2, size(phi_old, 1) - 1
        phi(i, j) = phi_old(i, j) &
            + weight_x * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
            + weight_y * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
        max_change = max(max_change, abs(phi(i, j) - phi_old(i, j)))
    end do
end do
```

Here `phi_old` and `phi` are the old and new temperature arrays.
`weight_x` and `weight_y` are the [stencil weights](heat-equation.md)
in the two spatial directions. Each concurrent iteration handles one
row `j` and has its own loop index `i`. The first index varies fastest,
so the inner loop walks through consecutive elements. Reset `max_change`
before every step so an earlier maximum cannot prevent convergence.

If the compiler lacks [Fortran 2023 reduction support](exercise-25-results.md),
`maxval(abs(phi - phi_old))` also works for these fixed boundaries.
It expresses a separate pass over the arrays, which can increase memory
traffic. The fused loop avoids requesting that pass.

## Why run another benchmark?

In [Exercise 22](exercise-22-results.md), GNU Fortran's automatically
parallelised `do concurrent` function took 12.553 ms on the 1025 × 1025
grid with eight threads. The explicit OpenMP subroutine took 14.705 ms.
Both took a fixed number of steps. The comparison also changes the
procedure interface, which can affect performance.

The [Exercise 25 extension](exercise-25-concurrent.md) added a convergence
check, but both solvers still used an OpenMP stencil. Only the separate
scan changed. To test whether we could remove **all explicit OpenMP
directives** from the numerical module, we adapted Exercise 26 and timed
the complete time loop with and without the fused check.

| Version | How the work is expressed |
|---|---|
| OpenMP | Exercise 26 solution. One team around the time loop, static distribution of rows and an OpenMP maximum reduction when checking convergence. |
| Concurrent 2D | A single `do concurrent (j=2:size(phi_old,2)-1, i=2:size(phi_old,1)-1)` over interior points. Add `reduce(max:max_change)` for the checked update. |
| Concurrent rows | The row loop above. For fixed steps omit the reduction clause and maximum calculation. |

Both concurrent variants keep the same driver, alternating buffers and
stencil arithmetic. The compiler decides how to execute each spatial
loop. It can still use an OpenMP runtime internally. The comparison
includes the way teams and synchronisation are managed across time steps,
so it cannot isolate the cost of the reduction clause alone.

## Results with four threads

> **These exploratory timings apply only to the tested system and builds.**
> Compiler versions, flags, grid dimensions, CPU placement and system load
> can change the ranking. Several timing ranges overlap substantially.
> Repeat the comparison on the target machine before choosing an implementation.

Each cell gives the **median time in milliseconds** followed by the
minimum and maximum over six measured runs. Compare across a row.
The step count differs between grids.

### Fixed steps without a convergence check

| Compiler | Grid | OpenMP | Concurrent 2D | Concurrent rows |
|---|---|---:|---:|---:|
| gfortran | 257 × 257 | 6.93 (5.78–11.18) | 7.99 (6.94–9.96) | 10.42 (8.63–13.74) |
| gfortran | 1025 × 1025 | 19.31 (13.48–43.65) | 22.63 (12.76–44.98) | 24.82 (16.24–71.96) |
| gfortran | 2049 × 1537 | 160.42 (119.56–242.09) | 181.32 (110.46–239.76) | 165.25 (146.98–196.83) |
| ifx | 257 × 257 | 7.06 (6.35–11.34) | 38.81 (32.72–59.83) | 9.54 (6.64–20.17) |
| ifx | 1025 × 1025 | 21.64 (12.77–32.27) | 85.78 (67.03–96.66) | 19.30 (14.56–27.14) |
| ifx | 2049 × 1537 | 161.49 (128.83–252.26) | 196.87 (132.19–259.62) | 149.04 (144.26–235.46) |

### Maximum rate of change checked at every step

| Compiler | Grid | OpenMP | Concurrent 2D | Concurrent rows |
|---|---|---:|---:|---:|
| gfortran | 257 × 257 | 8.02 (6.91–14.44) | 124.84 (118.28–158.33) | 120.02 (119.23–130.39) |
| gfortran | 1025 × 1025 | 20.73 (16.01–37.55) | 122.77 (90.88–256.67) | 150.10 (112.63–183.15) |
| gfortran | 2049 × 1537 | 108.29 (91.29–146.41) | 149.34 (114.97–182.42) | 132.04 (115.37–190.52) |
| ifx | 257 × 257 | 9.03 (7.51–11.66) | 40.44 (31.99–53.63) | 9.56 (7.23–14.67) |
| ifx | 1025 × 1025 | 27.89 (23.42–106.09) | 106.41 (85.35–115.25) | 32.09 (19.92–39.45) |
| ifx | 2049 × 1537 | 121.24 (99.71–147.87) | 136.86 (102.83–150.59) | 119.74 (90.38–154.59) |

**GNU Fortran.** On the smallest grid the two-index version took
about 8 ms without the check and 125 ms with it. Changing to rows
did little to close the gap with OpenMP for the checked solver.

**Intel Fortran.** Loop structure mattered even without a reduction.
On the middle grid, expressing concurrency over rows reduced the
fixed-step median from 85.78 to 19.30 ms. With the check enabled,
the row version was competitive with OpenMP on all three grids.

On the largest grid several checked runs had lower medians than their
unchecked counterparts. These were separate batches with considerable
variation. We cannot conclude that adding arithmetic made the solver
faster. The [Roofline experiment](exercise-28-results.md) shows why
speedups can level off once the stencil saturates memory bandwidth.
We did not measure bandwidth in this comparison.

## How we measured

We ran on an Intel Core i7-11800H under WSL2. These were temporary
variants of the [Exercise 26 solution](../source-code/exercise-26/solution/main.f90).
To recreate them, remove the OpenMP directives from a copy of the
numerical module and replace the spatial loops in both `advance_interior`
and `advance_checked` as described above. Keep the reset of `max_change`
and the stopping decision in the sequential time loop.

| Compiler | OpenMP flags | Concurrent flags |
|---|---|---|
| gfortran 16.2.0 | `-O3 -std=f2023 -fopenmp` | `-O3 -std=f2023 -fopenmp -ftree-parallelize-loops` |
| ifx 2026.3.0 | `-O3 -fiopenmp` | `-O3 -fiopenmp` |

| Grid points including edges | Time step | Steps |
|---|---:|---:|
| 257 × 257 | `1e-6` | 500 |
| 1025 × 1025 | `1e-7` | 60 |
| 2049 × 1537 | `5e-8` | 24 |

We used the [Exercise 12 timing helpers](../source-code/exercise-12/benchmark_auto.py)
with logical CPUs 0, 2, 4 and 6, four threads, dynamic teams disabled,
`OMP_PLACES=threads` and `OMP_PROC_BIND=close`. For each grid and mode
we discarded one warm-up per executable and shuffled the six executables
each round. The timer covered `integrate`, excluding initialisation and I/O.

We omitted the tolerance for fixed steps and used `--tolerance 1e-12`
for checked steps. Every checked run reached the step limit. This tests
the cost of checking each step, not the time saved by stopping early.
We compared final maxima and, when enabled, final rates. In a separate
129 × 97 check with 31 steps of `1e-6`, we verified thread placement
and compared full fields. The largest absolute difference from the GNU
OpenMP result was below `6e-16`.

## When is explicit OpenMP worth maintaining?

For this solver, try the simpler concurrent loop first. Check the
[compiler reports and worker activity](compiler-reports.md), verify
the field and measure a representative run. If it meets the application's
time budget, there is little reason to manage threads explicitly.

If the checked solver spends most of its time in a poorly parallelised
loop, the persistent OpenMP team and static row distribution in Exercise
26 are worth testing. OpenMP also gives direct control over scheduling
when the cost per row becomes uneven, as in the
[triangular plate extension](exercise-34-triangle.md). The regular plate gives
each interior row the same amount of work. It needs neither a task per
tile nor a critical section per point.

The useful lesson from the OpenMP exercises is how to recognise when
that extra control pays for the added code and synchronisation.
