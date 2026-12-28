# Exercise 8 — Group the simulation parameters

**Goal** — Define a derived type for the four numerical inputs, pass one
instance to a procedure and use its components throughout the simulation.
Allow 20 minutes for the introduction and 20 minutes for hands-on work.

The [starter](../source-code/exercise-08/skeleton/main.f90) is the working
[Exercise 7](exercise-07.md) solver. Look at its first procedure call.

```fortran
call read_options(nx, ny, dt, steps, output)
```

If you exchanged `nx` and `ny` here, would the compiler catch the mistake?
Both are integers. On a square grid, even a numerical check could miss
the mistake. In this exercise the call becomes

```fortran
call read_options(params, output)
```

The four numerical inputs travel together. The optional file name stays
separate because changing where the result is written does not change
the simulation.

## What belongs in the type?

| Component | Fortran type | Meaning | Initial value |
|---|---|---|---|
| `nx` | `integer` | Horizontal points including edges | `0` |
| `ny` | `integer` | Vertical points including edges | `0` |
| `dt` | `real(real64)` | Time step size | `0.0_real64` |
| `steps` | `integer` | Number of updates | `-1` |

These initial values deliberately fail validation if an option is missing.
Zero is a valid number of updates, so `steps` needs a different initial value.

Keep the spacings `dx`, `dy` and weights `rx`, `ry` local. They follow
from the inputs. Storing both `nx` and `dx`, for example, would let a
change to the grid size leave the stored spacing out of date.

## Minimum Fortran features

This smaller example shows the difference between defining a type,
declaring an instance and accessing a component.

```fortran
type :: grid_shape
    integer :: columns = 0, rows = 0
end type grid_shape

type(grid_shape) :: grid

grid%columns = 33
grid%rows = 25
```

- `type :: grid_shape` defines a new type. Each variable declared with
  `type(grid_shape)` has its own components.
- The percent sign selects a component. You can use it in expressions,
  assignments and procedure arguments.
- On entry to a procedure, a derived-type argument with `intent(out)`
  gets the default initial values of its components where specified.
  For this exercise, all four components have defaults.

## Complete the starter

1. Define `simulation_parameters` after `implicit none` in the main
   program. Use the table above. The internal procedure can see the type
   through host association, just as it can see `real64`.
2. Declare `type(simulation_parameters) :: params`. Remove the four
   separate input variables. Keep the loop counter `step` separate from
   the requested count `params%steps`.
3. Change the call and definition of `read_options`. Declare
   `type(simulation_parameters), intent(out) :: params` in the procedure.
   Remove the four assignments that previously marked missing options.
   Keep the initialisation of `position`.
4. Update the option branches and validation checks, including the
   stability limit. Change the assignment targets, keeping the option
   strings such as `'--nx'` unchanged.
5. Use components in the spacing and weight calculations, allocation,
   loop bound, snapshot call and final time calculation. For example,
   `dx = 1.0_real64 / (params%nx - 1)`. Keep the numerical procedures
   and command-line interface unchanged.

## Build and check

After the [first build](building.md#first-build), run these commands from
the repository root in Bash. Use a rectangular grid to expose swapped axes.

```sh
mkdir -p build/ex08
pixi run build ex08
./build/debug/bin/ex08 --nx 17 --ny 41 --dt 2e-4 --steps 7 -o build/ex08/field.txt
pixi run solve --nx 17 --ny 41 --dt 2e-4 --steps 7 -o build/ex08/reference.txt
pixi run compare build/ex08/reference.txt build/ex08/field.txt
```

Stop if compilation or execution fails. Expect **PASS** before and after
the refactoring. Check that the program still distinguishes a request for
the initial field from an incomplete command.

```sh
./build/debug/bin/ex08 --nx 17 --ny 41 --dt 2e-4 --steps 0
./build/debug/bin/ex08 --nx 17 --ny 41 --dt 2e-4
```

The first run should report time zero. The second should reject the
missing `--steps` option.

### Does assignment share the parameters?

Temporarily declare a second instance named `trial`. Immediately after
the call to `read_options`, insert the following lines.

```fortran
trial = params
trial%steps = 2 * trial%steps
print *, params%steps, trial%steps
```

Predict the two numbers, rebuild and run with `--steps 7`. You should see
7 and 14. Assignment copies the four scalar values. Changing `trial`
leaves the original simulation unchanged. Remove the temporary code.

## From an internal procedure to a shared module

Compare your components with the type in
[simulation_config.f90](../source-code/exercise-09/solution/simulation_config.f90)
and your internal procedure with
[command_line.f90](../source-code/command_line/command_line.f90).
The bindings inside the supplied type are covered in Exercise 9.
The [solution program](../source-code/exercise-08/solution/main.f90) imports
both definitions so that later exercises can use the same parser.

```fortran
use command_line, only: simulation_parameters, read_options
```

Your local definitions are sufficient for this exercise. To try the shared
version, remove the local type and the internal procedure, including the
now unused `contains`. Replace the `use arguments` line with the import
above and use the solution's `error stop` for allocation failures.
The [module notes](../source-code/command_line/README.md) explain the interface.

The CLI checks verify behaviour. Also check the source to confirm that
the four numerical inputs now pass through a single argument.

```sh
pixi run build ex08
pixi run python tests/check_cli.py "$PWD/build/debug/bin/ex08"
pixi run test -R ex08
```

The Python command checks your program. The last command checks the supplied solution.

Continue with [Exercise 9 — Compute spacings and weights with type-bound procedures](exercise-09.md).
