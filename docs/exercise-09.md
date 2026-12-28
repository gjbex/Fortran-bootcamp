# Exercise 9 — Compute spacings and weights with type-bound procedures

**Goal** — Bind four pure functions to `simulation_parameters` and use
them to configure the solver. Predict which results change when one input
changes. Allow 20 minutes for the introduction and 20 minutes for practice.

In [Exercise 8](exercise-08.md) the main program calculated four quantities
from the simulation parameters. A second program using the same grid would
need the same formulas. Give the type responsibility for those calculations
while keeping only the four independent inputs as data components.

## What should each function return?

The unit square has `nx` horizontal and `ny` vertical points, including
the edges. The time step is `dt`. These are components of `params`.

| Call | Meaning | Calculation | Value for 33 × 25 points and `dt = 0.0001` |
|---|---|---|---:|
| `params%dx()` | Horizontal spacing | `1.0_real64 / (nx - 1)` | 0.03125 |
| `params%dy()` | Vertical spacing | `1.0_real64 / (ny - 1)` | 0.0416667 |
| `params%rx()` | Horizontal stencil weight | `dt / dx()**2` | 0.1024 |
| `params%ry()` | Vertical stencil weight | `dt / dy()**2` | 0.0576 |

If you change only `nx` from 33 to 17, which values change? Predict
their new values before running the check below.

## Two uses of `contains`

Here is the pattern for a different calculation, the final simulation time.
This example shows the relevant parts of a module. You do not need to add
`final_time` to the exercise.

```fortran
type :: run_duration
    real(real64) :: dt
    integer :: steps
contains
    procedure :: final_time
end type run_duration

contains

pure real(real64) function final_time(self)
    class(run_duration), intent(in) :: self
    final_time = self%dt * self%steps
end function final_time
```

- **Inside the type**, `procedure :: final_time` binds a procedure to
  the type. The implementation appears **after the module's** `contains`.
- In `run%final_time()`, Fortran passes the object `run` as the first
  argument automatically. The name `self` is a convention. For an
  extensible type, the passed-object argument must be polymorphic,
  hence `class(run_duration)`. The caller can still declare `run` with
  `type(run_duration)`.
- `intent(in)` prevents modification of the object. The function is
  `pure` and assigns its return value to its own name. The parentheses
  distinguish a call such as `run%final_time()` from a stored component
  such as `run%dt`.

## Complete the starter

Edit only the two files in [the starter directory](../source-code/exercise-09/skeleton).
The build uses your own copy of the type with the shared command-line
parser. Other exercises continue to use the supplied type.

1. In [simulation_config.f90](../source-code/exercise-09/skeleton/simulation_config.f90),
   add a `contains` section inside `simulation_parameters`. Bind `dx`,
   `dy`, `rx` and `ry`.
2. After the module's `contains`, implement the spacing functions.
   Each returns a `real(real64)` value and takes
   `class(simulation_parameters), intent(in) :: self`. Access the
   dimensions through `self`. Use real division.
3. Implement the two weight functions. Call `self%dx()` or `self%dy()`
   to reuse the spacing calculations. Do not store additional components.
4. In [main.f90](../source-code/exercise-09/skeleton/main.f90), replace
   the four formulas following `read_options` with calls on `params`.
   Keep the resulting local variables. The grid and time step stay fixed
   throughout the run, so calculate the weights before the time loop.

## Build and check

After the [first build](building.md#first-build), run the independent
[parameter check](../source-code/exercise-09/check_parameters.f90) from
the repository root in Bash.

```sh
pixi run build ex09_check && ./build/debug/bin/ex09_check
```

Before adding the bindings, expect a compilation error about a missing
member. After completing the four functions, expect **PASS**. The check
changes the horizontal point count and then the time step on the same
object. It needs no command-line parsing or simulation.

Now verify the complete solver on a rectangular grid.

```sh
mkdir -p build/ex09
pixi run build ex09
./build/debug/bin/ex09 --nx 17 --ny 25 --dt 0.0002 --steps 7 -o build/ex09/field.txt
pixi run solve --nx 17 --ny 25 --dt 0.0002 --steps 7 -o build/ex09/reference.txt
pixi run compare build/ex09/reference.txt build/ex09/field.txt
```

Stop if any command fails. The original solver already passes this
comparison. Inspect the main program too. Are all four quantities now
obtained from the object?

## Check your reasoning

Reducing the horizontal interval count from 32 to 16 doubles the
horizontal spacing to 0.0625. Squaring that spacing in the denominator
reduces the horizontal weight to 0.0256. Both vertical quantities stay
unchanged. Doubling `dt` then doubles both weights without changing either
spacing. Calling the functions again reflects the new inputs. Local
variables assigned on an earlier call retain their old values.

Compare your [type and functions](../source-code/exercise-09/solution/simulation_config.f90)
and [main program](../source-code/exercise-09/solution/main.f90) with the supplied
solution. Run `pixi run test -R ex09` to check both the supplied functions
and the solver against Python.

Continue with [Exercise 10 — Does loop order matter?](exercise-10.md).
