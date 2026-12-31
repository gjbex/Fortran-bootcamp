# Exercise 25 extension — Reduce a maximum with Fortran 2023

**Optional exercise.** Can you express the stopping check from
[Exercise 25](exercise-25.md) without OpenMP directives in the scan?
Keep the stencil parallel and the maximum calculation in its own pass.

## What changes in Fortran 2023?

In [Exercise 12](exercise-12.md) every iteration wrote a different
temperature. Here every iteration contributes to the same maximum.
An ordinary `do concurrent` loop cannot update a shared running maximum
safely. Fortran 2023 adds the `reduce` locality specification.
For example, to sum a vector `values` of double-precision numbers, use

```fortran
total = 0.0_real64
do concurrent (i = 1:size(values)) reduce(+:total)
    total = total + values(i)
end do
```

The implementation can combine partial results in a different order.
The original value participates in the reduction. Set it before the
loop. The [Fortran 2023 feature overview](https://wg5-fortran.org/N2201-N2250/N2212.pdf#page=19)
describes the supported operations. Here we want `max` and all contributions
are absolute differences, so zero is a suitable starting value.

## Who calls the scan?

Do not replace only the `!$omp do` in the original persistent region.
Every OpenMP thread would encounter the Fortran loop and could scan the
entire plate. A shared accumulator would also risk conflicting updates.

The [supplied time loop](../source-code/exercise-25/concurrent/heat_equation.f90)
runs once per process. Each step uses an OpenMP parallel loop for the
stencil. After that region ends, the caller invokes `largest_change` once,
divides the result by the time step and checks the tolerance. The
[matched OpenMP version](../source-code/exercise-25/concurrent/openmp.f90)
uses a second parallel region for the scan. The two versions differ only
in how they compute that maximum.

## Your task

Edit [the starter](../source-code/exercise-25/concurrent/skeleton/change_scan.f90).

1. Replace the nested loops by one two-index `do concurrent` loop. Keep
   the interior bounds on both axes. Both grids have fixed cold edges.
2. Add `reduce(max:change)` to the loop header. Keep the pointwise update
   and initialise `change` before the loop on every call.
3. Predict whether the compiler will distribute rows or individual points.
   How would you check whether any threads are used?

## Build and check

CMake checks the compiler before enabling the extra targets. The core
exercises still use Fortran 2018. With a compatible compiler, run

```sh
pixi run configure
pixi run build ex25_concurrent ex25_concurrent_solution
OMP_NUM_THREADS=4 pixi run python tests/check_stopping.py build/debug/bin/ex25_concurrent
```

The [stopping tests](../tests/check_stopping.py) check zero steps, odd and
even final steps, equality with the tolerance and a rectangular plate
that stops at step 2,679. A serial loop can pass these tests. Check your
source against the [solution](../source-code/exercise-25/concurrent/solution/change_scan.f90)
as well.

## Test for parallel execution

Build the supplied Release versions on Linux and run the standalone
[scan check](../source-code/exercise-25/concurrent/check_scan.f90).

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex25_reductions
OMP_NUM_THREADS=4 OMP_DYNAMIC=false OMP_DISPLAY_AFFINITY=true ./build/release/bin/ex25_check_scan
```

This program calls only the Fortran reduction. It checks maxima at
different interior corners, excludes larger boundary values and checks a
second call with identical fields. A thread report from the full solver
could come from the stencil alone. A thread report here is evidence that
the compiler used a team for the scan. Neither the language nor a successful
numerical check guarantees threading.

Use the [benchmark and results](exercise-25-results.md) to compare your
prediction with the two compilers. Then return to
[Exercise 26](exercise-26.md) to remove the second pass.
The [fused solver comparison](do-concurrent-or-openmp.md) tests what
happens when the stencil also uses `do concurrent`.
