# Exercise 5 — Return one time step from a function

**Goal** — Write an internal function that takes the current temperature
field and two weights and returns the complete field one step later.
Keep the time loop and the three allocation moves in the main program.
Allow 20 minutes for the introduction and 20 minutes for hands-on work.

Start from [skeleton/main.f90](../source-code/exercise-05/skeleton/main.f90), the
working [Exercise 4 solution](exercise-04.md) with comments marking the
changes. Run it before editing. The numerical result should stay the same.

## What belongs in the function?

The main program decides **how many steps** to take and which array owns
the current field. The function computes **one step**. Its inputs are
`field`, the old temperatures, and `weight_x` and `weight_y`, the horizontal
and vertical [stencil weights](exercise-02.md#which-values-do-you-need).
The main program already computes these weights as `rx` and `ry`.

The body of the time loop should start with

```fortran
next_temperature(:, :) = advance(temperature, rx, ry)
```

In Exercise 3, `call initialise_temperature(...)` filled an output argument.
Here the function reference is an expression. Its value fills the entire
left-hand side, including the edges. What would happen if the function
assigned only the interior points?

## Minimum Fortran features

| Feature | Use in this exercise |
|---|---|
| `function ... result(updated)` | Declare the result variable `updated` inside the function. Assign its elements before reaching `end function advance`. |
| `pure` | Let the compiler enforce restrictions on side effects. The function cannot modify the main program's arrays or write a snapshot. |
| `intent(in)` | All three arguments are read-only. Use an assumed-shape array for the field and scalars for the weights. |
| Result shape | Declare `updated(size(field, 1), size(field, 2))` with type `real(real64)`. Its bounds depend on the input. No explicit allocation is needed. |
| Array sections | `updated(:, 1)` selects the bottom row and `updated(1, :)` the left column. A scalar assignment fills the selected elements. |

## Complete the starter

1. After `contains`, define
   `pure function advance(field, weight_x, weight_y) result(updated)`.
   Declare the arguments, result and local loop counters. Move the
   declarations of `i` and `j` out of the main program.
2. Set all four edges of the result to zero. Use `size` to obtain local
   extents `nx` and `ny` from `field`. These are also the last indices
   because the lower bounds are one.
3. Move the two spatial loops into the function. Read only from `field`,
   use the supplied weights and write the interior of `updated`. An
   internal function can still read host constants such as `dt` and
   `rx` even when it is pure. Use the arguments so other grids work too.
4. Replace the spatial loops in the main program with the assignment
   above. Remove the initial clearing of `next_temperature`. Keep both
   allocations, the initialisation call, the time loop, the swaps and
   the snapshot call in the main program.

## Build and check

After the [first build](building.md#first-build), run these commands
from the repository root in Bash. Use a separate directory so that
Exercise 4's snapshot stays available for comparison.

```sh
mkdir -p build/ex05
pixi run build ex05 && (cd build/ex05 && ../debug/bin/ex05 100)
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 100 -o build/ex05/expected.txt
pixi run compare build/ex05/expected.txt build/ex05/final.txt
```

Stop if compilation or execution fails. Expect **PASS** before and after
the change. A numerical comparison alone cannot show whether you have
extracted the function.

### Check one call by hand

Temporarily declare `real(real64) :: small(3, 3)` in the main program.
Before the time loop, insert

```fortran
small = 0.0_real64
small(2, 2) = 1.0_real64
print *, advance(small, 0.1_real64, 0.05_real64)
```

The centre is the only interior point. Both second differences equal
−2, so the new centre is `1 - 2*0.1 - 2*0.05 = 0.7` to rounding accuracy.
The other eight values should be zero. If the centre differs, check
which weights you used. If a bounds check fails, look for a loop bound
taken from the main grid. Remove the temporary lines afterwards.

## Check your reasoning

The function result has no initial values. Leaving its edges undefined
would overwrite the destination's edges with undefined values, which the
next step would read. The [solution](../source-code/exercise-05/solution/main.f90)
sets just the boundary before computing the interior. This avoids
clearing every interior point only to overwrite it immediately.

The left-hand section `next_temperature(:, :)` uses the existing allocation
and requires a matching shape. A compiler may compute the result directly
there or use a temporary array and copy the values. The latter adds
memory traffic on large grids. The subsequent `move_alloc` calls still
exchange allocations without copying their contents.

Run `pixi run test -R ex05` to check the supplied solution against Python
for 0, 1, 2, 99 and 100 steps.

Continue with [Exercise 6 — Create a heat equation module](exercise-06.md).
