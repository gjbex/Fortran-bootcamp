# Exercise 13 — Summarise a saved temperature field

**Goal** — Use array reductions to compute statistics and design a
subroutine that computes only the results requested by its caller.
Allow 20 minutes for the introduction and 20 minutes for the exercise.

This is a standalone analysis program. It reads a [snapshot](heat-equation.md#write-the-same-file-from-fortran)
from disk. Use a file from an earlier exercise or the supplied
[small example](../source-code/exercise-13/example.txt). No simulation
is needed.

## Read the data first

The example is a hand-made grid with five columns and four rows.
The first data row is the bottom edge. The header records the dimensions,
time step and number of completed steps.

```text
# 5 4 0.01 3
0 0 0 0 0
0 0.25 0.5 1 0
0 1 0 0 0
0 0 0 0 0
```

Predict the mean, the location of the first maximum and the number of
points **strictly above** 0.5. Include every grid point, even the cold
edges. This is the arithmetic mean of sampled values, with equal weight
per point. It is not a numerical integral of the temperature.

Check your predictions with the [Python reference](../source-code/python/temperature_stats.py).
Run all commands from the repository root in Bash.

```sh
pixi run stats source-code/exercise-13/example.txt
pixi run stats source-code/exercise-13/example.txt --peak-only
pixi run stats source-code/exercise-13/example.txt --profiles
```

## Minimum Fortran features

A reduction combines many array elements into a smaller result. Omit
`dim` to reduce over the entire array.

| Expression | Result |
|---|---|
| `minval(values)`, `maxval(values)` | Lowest and highest temperature |
| `sum(values)` | Sum of all temperatures |
| `size(values, kind=int64)` | Number of grid points as a 64-bit integer |
| `maxloc(values)` | Two integer subscripts of the first maximum in array element order |
| `count(values > limit, kind=int64)` | Number of true elements in the logical array produced by the comparison |

Use the `optional` attribute for outputs that a caller can omit. For
example, a procedure can return a minimum, a maximum or both.

```fortran
pure subroutine extremes(values, low, high)
    real(real64), intent(in) :: values(:, :)
    real(real64), optional, intent(out) :: low, high

    if (present(low)) low = minval(values)
    if (present(high)) high = maxval(values)
end subroutine extremes
```

The call `call extremes(field, high=maximum)` skips `low`. The keyword
`high` names the dummy argument and `maximum` is the caller's variable.
Positional arguments must precede keyword arguments. Test `present`
before assigning an optional output or computing its reduction.

## Average along one dimension

The `dim` argument identifies the dimension that **disappears** from
the result. Fortran stores the temperature at horizontal index `i` and
vertical index `j` in `values(i, j)`. On a grid with `nx` columns and
`ny` rows, the two reductions therefore produce different profiles.

| Average | Fortran sum | Divide by | Result | Python equivalent |
|---|---|---|---|---|
| Over x, at each fixed y | `sum(values, dim=1)` | `size(values, dim=1)` | `ny` row means, bottom to top | `field.mean(axis=1)` |
| Over y, at each fixed x | `sum(values, dim=2)` | `size(values, dim=2)` | `nx` column means, left to right | `field.mean(axis=0)` |

For example, the second row contains five values. Their sum is 1.75,
so the second entry in the mean over x is 0.35. How many values enter
the second column mean? Predict its value before running the program.

Python reads the same data as `field[j, i]` and numbers axes from zero.
This explains why the vertical direction is Fortran dimension 2 and
NumPy axis 0.

## Complete the starter

The [starter](../source-code/exercise-13/skeleton/main.f90) handles
options, reading and printing. It initially prints placeholder values.

1. Add an internal pure subroutine named `compute_statistics`. Its required
   inputs are the rank-two real array `values` and the real scalar
   `limit`. Use `real64` for both.
2. Declare seven optional outputs with `intent(out)`. Use real scalars
   for `minimum`, `maximum` and `average`, a default integer array of
   length two for `peak_location`, and an `integer(int64)` scalar for
   `count_above_threshold`.
   Add two rank-one `real(real64)` outputs, `mean_over_x` and
   `mean_over_y`. Use the size of the remaining dimension for each length.
3. Guard each reduction separately. Divide the sum by the number of
   points to compute the mean. Compute `peak_location` even if the caller
   requests it without `maximum`.
4. Replace the placeholder assignments with an `if (peak_only) then`
   branch and an `else` branch. Pass `field` and `threshold` positionally
   and request the outputs by keyword. In peak-only mode request just
   `maximum` and `peak_location`. In the default mode request the five
   summary outputs. The caller uses the same names as the keywords,
   as in `peak_location=peak_location`.
5. In the supplied `if (profiles)` block, replace the two placeholder
   assignments with a second call requesting only the profiles by keyword.
   Guard each profile reduction independently with `present`. The
   `--profiles` option adds the profiles to the summary and cannot be
   combined with `--peak-only`.

## Build and check

After the [first build](building.md#first-build), run

```sh
pixi run build ex13
./build/debug/bin/ex13 source-code/exercise-13/example.txt
./build/debug/bin/ex13 source-code/exercise-13/example.txt --peak-only
./build/debug/bin/ex13 source-code/exercise-13/example.txt --profiles
./build/debug/bin/ex13 source-code/exercise-13/example.txt --threshold 1
pixi run python tests/check_stats.py ./build/debug/bin/ex13
```

| Quantity | Expected result for the example |
|---|---|
| Grid and final time | 5 × 4 at time 0.03 |
| Minimum and maximum | 0 and 1 |
| Mean | 2.75 divided by 20, giving 0.1375 |
| Mean over x, by y | 0, 0.35, 0.20, 0 |
| Mean over y, by x | 0, 0.3125, 0.125, 0.25, 0 |
| First maximum | `(4, 2)` |
| Count above 0.5 | 2 |
| Count above 1 | 0 |

The two maxima are at `(4, 2)` and `(2, 3)`. Fortran visits the first
subscript fastest, so it reaches the first of these before moving to
row 3. Python reads rows first and reports the same one-based horizontal
and vertical indices. The reference converts NumPy's zero-based row
and column indices explicitly.

## Check your reasoning

Average the four row means, then average the five column means. Both
should reproduce the overall mean of 0.1375 because every row has the
same length and every column has the same height. A square grid can hide
an incorrect divisor, which is why this example uses a rectangular grid.

Compare your code with the [solution](../source-code/exercise-13/solution/main.f90).
Use `pixi run test -R ex13` to test the supplied program. The checks
compare floating-point results approximately because summation order
can affect rounding. Locations and counts must agree exactly on the
same input file.

Why guard each reduction instead of computing everything and printing
only the requested values? Each reduction can require another pass over
the field. Peak-only mode avoids the minimum, sum and threshold count.
For very large fields, a single explicit loop that combines reductions
may reduce memory traffic. Preserving the first maximum in a tie is
one detail to watch when parallelising such a loop.

In [Exercise 14](exercise-14.md), use a maximum reduction to decide
when to stop the simulation.
