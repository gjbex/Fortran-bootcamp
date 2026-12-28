# Exercise 3 — Encapsulate the initialisation

**Goal** — Extract the initialisation from [Exercise 2](exercise-02.md)
into an internal subroutine. Give it enough information to initialise
another grid without changing the main program's temperature field.
Allow 20 minutes for the introduction and 20 minutes for hands-on work.

The [starter](../source-code/exercise-03/skeleton/main.f90) already solves the
problem correctly. This exercise changes the structure of the program.
Keep the single time step and the output call unchanged.

## What belongs in the interface?

The caller owns the array and knows the grid spacings. The subroutine
fills the array, including its edges. In the main program, replace the
initialisation block with this call.

```fortran
call initialise_temperature(temperature, dx, dy)
```

The names in the call are **actual arguments**. The corresponding names
in the subroutine definition are **dummy arguments**. Here they match by
position.

| Actual argument | Dummy argument | Purpose |
|---|---|---|
| `temperature` | `field` | Two-dimensional array to fill |
| `dx` | `dx` | Horizontal spacing to read |
| `dy` | `dy` | Vertical spacing to read |

## Minimum Fortran features

- **Internal subroutine.** Place `subroutine initialise_temperature(field, dx, dy)`
  after the supplied `contains` and finish with
  `end subroutine initialise_temperature`. The compiler can check calls
  against this definition automatically.
- **Argument intent.** Use `intent(in)` for values the procedure only
  reads. For this real array, `intent(out)` makes its previous values
  undefined on entry. Which elements would be left undefined if you moved
  only the nested loops?
- **Assumed shape.** Declare the array with `field(:, :)`. Each colon
  takes its extent from the caller's array. The lower bounds default to
  one. Use `size(field, 1)` for the number of columns and
  `size(field, 2)` for the number of rows.
- **Scope.** An internal procedure can see names from its enclosing
  program. This is called host association. Use the existing `real64`
  kind, but get all grid data through the arguments. The dummy arguments
  `dx` and `dy` are local to the procedure even though the main program
  uses the same names. Give the procedure its own loop counters too.

## Complete the starter

1. Run the numerical check below before editing. Expect **PASS**.
2. Define the subroutine after `contains`. Declare all three arguments
   as `real(real64)` with appropriate shapes and intents.
3. Move the declaration of `pi` and the coordinates `x` and `y` into the
   subroutine. Declare local integer counters `i` and `j` there.
   Keep the main program's separate `i` and `j` for the time step.
4. Move the whole-array assignment and both initialisation loops into
   the subroutine. Adapt the array name, loop bounds, subscripts and
   spacings. Keep the first subscript varying fastest.
5. Insert the call where the initialisation used to be. Rebuild and
   repeat the check.

## Build and check

After the [first build](building.md#first-build), run these commands
from the repository root in Bash. The program writes the same filename
as Exercise 2, so use a separate working directory.

```sh
mkdir -p build/ex03
pixi run build ex03 && (cd build/ex03 && ../debug/bin/ex03)
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 1 -o build/ex03/expected.txt
pixi run compare build/ex03/expected.txt build/ex03/step-01.txt
```

Stop if compilation or execution fails. The comparison checks the saved
result after one step. It cannot tell whether you extracted a procedure.

### Can the same procedure fill a different array?

Temporarily add this declaration alongside the main program's arrays.

```fortran
real(real64) :: small(5, 3)
```

Immediately after the call that fills `temperature`, add

```fortran
call initialise_temperature(small, 0.25_real64, 0.5_real64)
print *, small(:, 2)
```

Run the check again. The colon in `small(:, 2)` selects every column
of the middle row. Expect approximately **0, 0.9571, 1, 0.4571, 0**
and another **PASS** for the main grid. Then remove the temporary lines.

If bounds checking fails, look for `nx` or `ny` in the subroutine.
If the interior values are wrong, check that `dx` and `dy` are declared
as dummy arguments and used on the matching axes. If the main grid
changes, check which array you assigned.

## Check your reasoning

The [complete solution](../source-code/exercise-03/solution/main.f90) sets
the entire output array to zero before filling its interior. Without
that assignment, the four edges would be undefined. The first time step
reads those edges when updating their neighbours.

The procedure needs no extra array for its result. The caller supplies
the storage and the array already carries its dimensions. The time step
and snapshot writer stay in the main program because neither is needed
to initialise the plate.

Run `pixi run test -R ex03` to check the supplied solution against Python.

Continue with [Exercise 4 — Advance the plate through time](exercise-04.md).
