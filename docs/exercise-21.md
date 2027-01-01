# Exercise 21 — Array-valued function or subroutine?

**20 minutes of teaching and 20 minutes of practice.** Convert the
one-step function into a pure subroutine. Check its result and measure
whether the choice of interface affects performance.

## Does returning an array require a copy?

The [function](../source-code/exercise-06/solution/heat_equation.f90)
returns a complete temperature grid. The [timed driver](../source-code/exercise-12/solution/main.f90)
already owns two allocated grids and uses this assignment.

```fortran
phi(:, :) = advance(phi_old, rx, ry)
```

The compiler could allocate a temporary grid for the result, compute
the update there and copy it to the destination. It could also pass the
destination to the function as storage for the result. Predict which
you expect on your system. Would an extra copy matter more for a grid
that fits in cache or one that exceeds it?

A subroutine lets the caller pass the destination explicitly.

```fortran
call advance(phi_old, phi, rx, ry)
```

Here `phi_old` is the current field, `phi` receives
the new field and `rx` and `ry` are the horizontal and vertical
[stencil weights](heat-equation.md#one-time-step). Both variants use
the original plate with cold outer edges. We omit the Exercise 20 heater,
early stopping and checkpointing to isolate the one-step calculation.

## Your task

The starter is a working copy of the function version. **Until you
change it, both executables benchmark the function.**

1. In [skeleton/heat_equation.f90](../source-code/exercise-21/skeleton/heat_equation.f90),
   change `advance` into a `pure subroutine`. Remove the `result`
   clause and make `phi` the second dummy argument. Update the
   closing statement too.
2. Keep `phi_old`, `weight_x` and `weight_y` as `intent(in)`. Give
   `phi` the intent that tells the caller its old contents are
   discarded. Retain the explicit shape
   `phi(size(phi_old, 1), size(phi_old, 2))`. The caller supplies a
   separate, contiguous array of the same shape.
3. Keep all four boundary assignments. With `intent(out)` the previous
   values of this real array become undefined on entry. An earlier
   initialisation to zero cannot take their place.
4. In [skeleton/main.f90](../source-code/exercise-21/skeleton/main.f90),
   replace the function assignment with the subroutine call. Leave the
   timer, loop order, arithmetic and three `move_alloc` calls unchanged.

Why keep two arrays? Passing the same grid for both arguments would
allow one update to overwrite values still needed by its neighbours.
It would also violate Fortran's argument association rules here.

## Build and check

From the repository root, compare the complete fields before timing.

```sh
pixi run build ex21_baseline ex21
mkdir -p build/ex21
opts="--nx 33 --ny 25 --dt 0.0001 --steps 100"
./build/debug/bin/ex21_baseline $opts -o build/ex21/function.txt
./build/debug/bin/ex21 $opts -o build/ex21/subroutine.txt
pixi run compare build/ex21/function.txt build/ex21/subroutine.txt
```

Expect agreement to double precision. Check the
[solution module](../source-code/exercise-21/solution/heat_equation.f90)
and [solution driver](../source-code/exercise-21/solution/main.f90).
Run `pixi run test -R ex21` for the supplied implementations. The
[one-step test](../tests/test_ex21.f90) starts with a single hot point
and checks every output element, including the edges.

## Measure the time per update

Use release builds. The [benchmark](../source-code/exercise-21/benchmark.py)
checks both fields against Python on a rectangular grid. It discards one
warm-up per program and grid, alternates the order of the two programs
and checks their final maxima each round.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_baseline ex21
pixi run python source-code/exercise-21/benchmark.py --repeats 24
```

The timer covers repeated one-step calls, boundary assignments and
buffer swaps. Allocation of the two grids, initialisation, file output
and the final maximum are outside the timer. Repetition makes the
interval easier to measure. Divide the median time in milliseconds by
the number of steps and multiply by 1,000 to obtain microseconds per step.

| Grid | Steps | Function (µs/step) | Subroutine (µs/step) | Subroutine wins |
|---|---:|---:|---:|---:|
| 33 × 25 | 30,000 | | | |
| 1025 × 1025 | 20 | | | |
| 2049 × 1537 | 8 | | | |

The reported ratio divides the subroutine median by the function
median. Values below one favour the subroutine. How often did it win
in the same round? Repeat the experiment. Does your conclusion change?

To benchmark the supplied solution, run

```sh
pixi run cmake --build --preset release --target ex21_baseline ex21_solution
pixi run python source-code/exercise-21/benchmark.py --solution --repeats 24
```

Compare your observations with the [sample results and compiler diagnostics](exercise-21-results.md).
Timings alone cannot tell you whether the compiler created a temporary.

**Optional extension.** [Compare both interfaces with gfortran and ifx](exercise-21-compilers.md).
Does the same change help both compilers on the larger grids?
Then [test host-specific and interprocedural optimisation](exercise-21-optimisations.md)
to see whether the compiler can eliminate a copy across procedure boundaries.

For independent practice, try the [optional spatial blocking capstone](modern-fortran-capstone.md).
It uses this serial solver and requires no parallel programming.

This serial solver is the common starting point for two independent tracks.
For OpenMP, [revisit automatic parallelisation](do-concurrent-openmp.md)
and [share the stencil rows](exercise-22.md). For MPI, [meet the processes](exercise-35.md)
before distributing the plate.
