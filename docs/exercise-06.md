# Exercise 6 — Create a heat equation module

**Goal** — Make `initialise_temperature` and `advance` available to a second
program without copying their implementations. Choose which names the
module exports and which names each program imports. Allow 20 minutes for
the introduction and 20 minutes for the exercise and checks.

The [starter program](../source-code/exercise-06/skeleton/main.f90) still
works exactly as in [Exercise 5](exercise-05.md). Both numerical procedures
are internal to that program. A [second program](../source-code/exercise-06/check_module.f90)
needs just those two procedures to check a small grid. It has no time loop,
command-line arguments or snapshot writer.

## What goes where?

| File | Responsibility |
|---|---|
| [skeleton/heat_equation.f90](../source-code/exercise-06/skeleton/heat_equation.f90) | Initialise a field and compute one update. |
| [skeleton/main.f90](../source-code/exercise-06/skeleton/main.f90) | Choose the grid and step count, allocate storage, run the time loop, swap arrays and request output. |
| [snapshot_io.f90](../source-code/exercise-16/solution/snapshot_io.f90) | Write snapshots. This module is already complete. |

Before moving the procedures, look for names they obtain from the main
program. Which of those names will they still need on a different grid?

## Minimum Fortran features

- **Module scope.** A `module` is a separate program unit. Its declarations
  precede `contains` and its procedures follow it. Each procedure can see
  the module's declarations through host association. It can no longer
  see the main program's declarations.
- **Access control.** A standalone `private` statement makes names private
  by default. Use `public :: name1, name2` to export selected names.
- **Selective imports.** In a program or module, put
  `use module_name, only: name1, name2` before `implicit none`. This tells
  the reader where each name comes from. The compiler also gets the
  procedure interfaces for argument checking.
- **Pure subroutine.** Declare `initialise_temperature` as `pure`.
  It can fill its `intent(out)` array using the supplied spacings.
  The compiler enforces restrictions on side effects, including writes
  to files or module variables.

## Complete the starter

1. In `skeleton/heat_equation.f90`, import `real64` from `iso_fortran_env`.
   Keep `implicit none`. Make all names private by default and expose
   only `initialise_temperature` and `advance`.
2. Move the complete subroutine and function from `skeleton/main.f90`
   to the module, after its `contains`. Add `pure` to
   `initialise_temperature` and keep it on `advance`. Preserve both
   argument lists and numerical implementations.
3. In `skeleton/main.f90`, import just those two procedures from
   `heat_equation`. Keep the main program's own `real64` import.
   Why does the main program still need its `contains` statement?
4. Leave the time loop and the three `move_alloc` calls unchanged.
   The build already includes both source files.

## Build and check

After the [first build](building.md#first-build), run these commands
from the repository root in Bash. First check your module independently.

```sh
pixi run build ex06_check && ./build/debug/bin/ex06_check
```

Before the move, the compiler reports that the module lacks the two
procedures. Afterwards, expect **PASS**. The second program checks that
the centre of a 3 × 3 plate starts at 1 and cools to 0.84 after one step
with both weights equal to 0.04. It checks all four edges too.

Now verify the complete simulation. Stop if building or running fails.

```sh
mkdir -p build/ex06
pixi run build ex06 && (cd build/ex06 && ../debug/bin/ex06 100)
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 100 -o build/ex06/expected.txt
pixi run compare build/ex06/expected.txt build/ex06/final.txt
```

Expect **PASS**. This comparison alone also passes for the unmodified
starter. The independent program establishes that a second caller can
actually use the module.

## Check your reasoning

The [solution module](../source-code/exercise-06/solution/heat_equation.f90)
gets the precision kind from `iso_fortran_env`. The array shapes, spacings
and weights already come through arguments. The [main program](../source-code/exercise-06/solution/main.f90)
uses `real64` in its own declarations and keeps `read_step_count` as an
internal function, so it still needs `contains`.

CMake builds the module before compiling programs that use it. The
compiler reads the generated `.mod` file to check the interface. The
linker gets the compiled procedures from the static library. The starter
and solution have separate build directories for their module files.

Run `pixi run test -R ex06` to test the supplied solution independently
and against Python for 0, 1, 2, 99 and 100 steps.

Continue with [Exercise 7 — Configure the simulation from the command line](exercise-07.md).
