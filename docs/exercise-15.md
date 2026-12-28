# Exercise 15 — Single or double precision?

**Core session — 20 minutes of teaching and 20 minutes of practice.**
Adapt the [Exercise 14 solver](exercise-14.md) so that one source
implements both precisions. Measure how much the resulting fields differ
after the same number of updates. The two extensions are optional.

## Working precision

A real variable's *kind* determines its representation. The kind number
itself is compiler dependent. Use the named constants `real32` and
`real64` from `iso_fortran_env` for 32-bit and 64-bit reals on the
bootcamp compiler.

Read [single.f90](../source-code/exercise-15/single.f90) and
[double.f90](../source-code/exercise-15/double.f90). Both define a module
called `working_precision` with a constant `wp`. CMake compiles exactly
one of them into each executable. The choice is fixed at compile time.

```fortran
use working_precision, only: wp
implicit none
real(wp) :: value

value = 0.1_wp
print *, storage_size(value), precision(value), epsilon(value)
```

* `storage_size` gives the number of bits per element.
* `precision` gives the model's decimal precision.
* `epsilon` gives the gap from one to the next larger representable value.
  The spacing varies with magnitude.
* `tiny` and `huge` give the smallest positive normal and largest finite
  model numbers. `range` gives the decimal exponent range.

Why write `0.1_wp`? With the default compiler settings, `real(0.1, wp)`
first rounds the literal to default real precision. Widening that value
cannot recover the lost digits. Integer constants such as the `2` in
the stencil are exact in both precisions.

## Your task

The starter builds and runs, but **both targets initially use 64-bit
fields**. Keep the two supplied precision modules unchanged.

1. In [heat_equation.f90](../source-code/exercise-15/skeleton/heat_equation.f90),
   import `wp` and use it for all real arguments, results, local variables
   and real literals. Check the calculation of pi and the boundary values.
2. In [main.f90](../source-code/exercise-15/skeleton/main.f90), use `wp`
   for the three allocatable arrays, grid spacings, weights and the zero
   used to initialise the second grid. All arrays exchanged by
   `move_alloc` must have matching kinds.
3. Keep the shared configuration in double precision. Convert the results
   of its four functions once, for example `dx = real(params%dx(), wp)`.
   Leave the clock calculation, time step and tolerance in double precision.
4. Calculate the maximum absolute temperature difference in working
   precision. Convert that one scalar to `real64` before dividing by the
   time step. Convert the final field to `real64` only when writing a
   snapshot. This may allocate a full-sized temporary outside the timer.

## Build and check

Run from the repository root after [configuring the build](building.md).
Predict the values of `field_bits` before running each program.

```sh
pixi run build ex15 ex15_single
mkdir -p build/ex15
opts="--nx 33 --ny 25 --dt 0.0001 --steps 100"
pixi run solve $opts -o build/ex15/reference.txt
./build/debug/bin/ex15 $opts -o build/ex15/double.txt
./build/debug/bin/ex15_single $opts -o build/ex15/single.txt
pixi run compare build/ex15/reference.txt build/ex15/double.txt
pixi run compare build/ex15/reference.txt build/ex15/single.txt --atol 1e-6 --rtol 0
pixi run visualize build/ex15/reference.txt build/ex15/single.txt -o build/ex15/error.png
```

Record the maximum absolute error for each run. Expect 64 and 32 bits
per element, with about 15 and 6 decimal digits respectively. On the
tested GNU Fortran build the errors were zero and about `1.89e-7`.
The absolute tolerance of `1e-6` is for this example. Python uses the same
discretisation, so this comparison cannot measure discretisation error.

Repeat with `--steps 0`. Which differences are already present before
the first stencil update? Grid coordinates and the sine functions also
use the selected precision.

Check your own builds, including stopping behaviour, with

```sh
pixi run python tests/check_precision.py ./build/debug/bin/ex15 ./build/debug/bin/ex15_single
```

Compare [main.f90](../source-code/exercise-15/solution/main.f90) and
[heat_equation.f90](../source-code/exercise-15/solution/heat_equation.f90)
with your code. The supplied targets are `ex15_solution` and
`ex15_solution_single`. Run `pixi run test -R ex15` to check them.

## Design for a change of precision

Imagine starting again at Exercise 1. Even if you only plan to use
double precision, **define `wp` in one module from the start**. Initially
you need only [double.f90](../source-code/exercise-15/double.f90).
When you want to try single precision, change that one definition and
rebuild all its users. To keep both builds side by side, select the
module per target as in [Exercise 15's CMake file](../source-code/exercise-15/CMakeLists.txt).

Suppose you add a function to compute the grid spacing from the number
of points, including both endpoints of the unit interval. In a module
that imports `wp`, you could write

```fortran
pure function spacing_on_unit_interval(points) result(dx)
    integer, intent(in) :: points  ! At least two points
    real(wp) :: dx

    dx = 1.0_wp / (points - 1)
end function spacing_on_unit_interval
```

Why does the kind of the numerator matter? With `1`, integer division
gives zero for more than two points. With `1.0`, division takes place
in default real precision, even when `dx` is double precision. With
`1.0_wp`, the division follows the chosen working precision.

Use these questions when reviewing a new procedure.

* **Which values should change precision together?** Use `real(wp)`
  consistently for field arguments, results, local variables and work
  arrays. Use `_wp` on real literals and `real(value, wp)` for explicit
  conversions. Keep procedures in modules so the compiler can check
  that callers pass arguments of the expected kind.
* **Which interfaces need a fixed precision?** In this solver the
  configuration and snapshot writer use `real64`. Convert the weights
  once before the loop and the field only when writing it. If you save
  frequently, consider a writer that accepts either kind to avoid
  repeatedly allocating and converting an entire grid.
* **How will you catch a mistake?** Build and test both kinds whenever
  the kernel changes. Check the field against a reference at a fixed
  step count, then test the stopping decision separately. A tolerance
  that works in double precision can miss rounding problems in single
  precision, as the [convergence experiment](exercise-15-results.md#when-does-the-stopping-test-succeed)
  illustrates.

## Optional extension 1 — Performance

Use release builds and equal update counts. Leave early stopping disabled.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex15 ex15_single
pixi run python source-code/exercise-15/benchmark.py
```

To benchmark the supplied solution instead, use

```sh
pixi run cmake --build --preset release --target ex15_solution ex15_solution_single
pixi run python source-code/exercise-15/benchmark.py --solution
```

The [benchmark](../source-code/exercise-15/benchmark.py) checks field
sizes in bits and compares a small rectangular case with Python. It
then discards one warm-up per program and grid, alternates the order
over six measured rounds and checks final maxima within `1e-5`.
Only the time loop is timed, including boundary updates and swaps.
Initialisation, output conversion and file I/O are excluded.

| Grid | Updates | Double median (ms) | Single median (ms) | Single / double time |
| --- | ---: | ---: | ---: | ---: |
| 129 × 97 | 1,000 | | | |
| 1025 × 1025 | 20 | | | |
| 2049 × 1537 | 8 | | | |

A ratio below one favours single precision. Compare the spread of
timings and the number of rounds won. Repeat with `--repeats 12` if
the result is unclear. Single precision halves the storage per grid.
Cache capacity, memory bandwidth and vectorisation can all affect the
speedup. Why might the ratio change with grid size?

## Optional extension 2 — Can rounding fool the stopping test?

On a 3 × 3 grid only the centre changes. Let $u$ be its current
temperature and $\Delta t$ the time step. Each stencil weight is
$4\Delta t$ and all four neighbours are zero. In exact arithmetic
the next temperature is $u(1-16\Delta t)$. Starting at $u=1$, the
first absolute rate is therefore 16 for either time step below.

```sh
for dt in 0.03125 1e-9; do
    for tol in 4 1 0.01; do
        for solver in ex15 ex15_single; do
            echo "$solver dt=$dt tolerance=$tol"
            ./build/debug/bin/$solver --nx 3 --ny 3 --dt "$dt" --steps 10 --tolerance "$tol"
        done
    done
done
```

For the supplied solution, substitute `ex15_solution ex15_solution_single`
in the inner loop. Record the stopping reason, completed steps, final
maximum and measured rate.

With `dt=0.03125`, the centre temperature halves on each step. Both
builds should stop at steps 3 and 5 for tolerances 4 and 1, then reach
the cap for 0.01. With `dt=1e-9`, the first decrease is only
`1.6e-8`. It rounds away near one in single precision. The stored
temperature remains one, so the measured rate is zero and even the
strictest tolerance succeeds immediately. Double precision still sees
a rate near 16 after ten steps.

Why does tightening the tolerance fail here? The subtraction sees two
identical stored values. Widening the result afterwards cannot restore
the change. Check the time step and precision before interpreting a
zero rate as evidence of steady state.

Compare your observations with the [performance and convergence results](exercise-15-results.md).

Continue with [Exercise 16](exercise-16.md) to remove the full-grid
conversion from the snapshot call using a generic interface.
