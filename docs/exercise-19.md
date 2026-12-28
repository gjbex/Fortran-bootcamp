# Exercise 19 — Write an elemental function for a material property

**20 minutes of teaching and 20 minutes of practice.** Read a saved
temperature field and estimate the relative thermal diffusivity at
every grid point. Write one scalar function and call it with both a
scalar and a two-dimensional array. There is no time loop in this exercise.

## Predict the result

Read the [material model](heat-equation.md#temperature-dependent-diffusivity-for-post-processing).
For a dimensionless temperature $u$ and a dimensionless sensitivity
$\beta=0.1$, the relative thermal diffusivity $a$ is

$$
a(u) = 1 + \beta u.
$$

On a 3 × 3 grid after one update with time step 0.01, the centre
temperature is 0.84 and the eight edge temperatures are zero.
The centre ratio is therefore 1.084. What would go wrong if you
applied the function only to the interior and left the edges at zero?

## One function, different argument shapes

You already used the elemental intrinsic `abs` in Exercise 14. You can
give a function of your own the same behaviour. For example, this
function converts a ratio to a percentage change from its reference.

```fortran
pure elemental function percent_change(ratio) result(change)
    real(wp), intent(in) :: ratio
    real(wp) :: change

    change = 100.0_wp * (ratio - 1.0_wp)
end function percent_change
```

All dummy arguments and the result of an elemental function are
scalars. At the call site, the compiler applies the function separately
to corresponding elements of the array arguments. Any scalar argument
supplies the same value at every point. If several arguments are arrays,
they must have the same shape.

| Actual arguments to `relative_diffusivity` | Result |
|---|---|
| One temperature and one sensitivity | Scalar |
| One row of temperatures and one sensitivity | Rank-one array |
| Temperature grid and one sensitivity | Grid with the same shape |
| Temperature grid and a matching sensitivity grid | One ratio per corresponding pair |

An elemental function is pure by default. We write `pure` explicitly
to highlight that the function computes a result without modifying
its inputs or performing external I/O. A pure function alone does not
gain elemental array semantics. The compiler can vectorise independent
evaluations, but `elemental` guarantees neither vectorisation nor threads.

## Your task

Edit [skeleton/main.f90](../source-code/exercise-19/skeleton/main.f90).
The supplied code imports `real64` under the local name `wp` and uses
`allocate(diffusivity_ratio, mold=temperature)` to allocate a matching
array without copying any temperature values.

1. Declare `beta` as a named constant with the value `0.1_wp`.
2. After `contains`, define `relative_diffusivity(temperature, sensitivity)`.
   Use two scalar `real(wp)` arguments with `intent(in)` and a scalar
   result. Use the argument `sensitivity` in the formula so callers
   can choose the material.
3. Replace the first placeholder with a call using `maxval(temperature)`
   and `beta`. Assign this scalar result to `at_peak`.
4. Replace the second placeholder with a single call using the entire
   temperature array and `beta`. Assign the result to
   `diffusivity_ratio(:, :)`, including the edges. No explicit loops or
   separate array function are needed.

## Build and check

Run from the repository root. Start with the hand calculation.

```sh
pixi run build ex19
mkdir -p build/ex19
pixi run solve --nx 3 --ny 3 --dt 0.01 --steps 1 -o build/ex19/small.txt
./build/debug/bin/ex19 build/ex19/small.txt build/ex19/ratio.txt
cat build/ex19/ratio.txt
```

Expect 1 at every edge and 1.084 at the centre, up to rounding.
The unmodified starter produces ones everywhere. Now try a rectangular
grid and plot the result.

```sh
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 100 -o build/ex19/temperature.txt
./build/debug/bin/ex19 build/ex19/temperature.txt build/ex19/diffusivity.txt
pixi run visualize build/ex19/diffusivity.txt --quantity diffusivity -o build/ex19/diffusivity.png
pixi run python tests/check_diffusivity.py ./build/debug/bin/ex19
```

Expect a minimum of 1 and a maximum near 1.08703524. The scalar result
at the hottest point should match the maximum because the sensitivity
is positive and uniform. The Python check compares every element with
a NumPy calculation and checks that the grid and time metadata survive.

Use a separate output file. The ordinary text header has no quantity
label. **Never restart the heat solver from a diffusivity file.**
The plotting option selects the colour scale and label. It does not
convert temperatures to diffusivities.

Compare your program with the [solution](../source-code/exercise-19/solution/main.f90).
Run `pixi run test -R ex19` to check the supplied solution.

## Check your understanding

* Remove `elemental` temporarily but keep `pure`. Which call now fails
  to compile? Restore the keyword and rebuild.
* Try `beta = 0.0_wp`. How much of the original temperature pattern is
  visible in the property field? Restore the original constant before
  running the automated check.
* Could you apply the five-point stencil by passing only one temperature
  to an elemental function? Each update also needs its neighbours. You
  would need to supply those values as additional arguments, for example
  through matching array sections.

Continue with [Exercise 20](exercise-20.md) to use a logical mask to
hold a region of the plate at a fixed temperature.
