# Exercise 11 — Array syntax or explicit loops?

**Goal** — Express the five-point stencil as one assignment to an array
section. Check that it produces the same field as the explicit loops,
then decide whether you can measure a performance difference. Allow
20 minutes for the introduction and 20 minutes for the experiment.

Start from the [Exercise 11 stencil](../source-code/exercise-11/skeleton/heat_equation.f90).
It uses the original first-index-inner loops. In [Exercise 10](exercise-10.md)
we deliberately changed the traversal order. Here we give the compiler
the same calculation in two different forms.

## From one point to a whole section

Fortran array arithmetic acts element by element. Array operands must
have the same shape. Their subscript ranges can start at different
values. A scalar multiplier applies to every element of a section.

For example, consider one row of a grid with six columns. The row number
is `j`. The section `field(2:5, j)` contains four interior values because
Fortran includes both endpoints.

| Position in the section | 1 | 2 | 3 | 4 |
|---|---:|---:|---:|---:|
| Centre column | 2 | 3 | 4 | 5 |
| West neighbour column | 1 | 2 | 3 | 4 |
| East neighbour column | 3 | 4 | 5 | 6 |

The horizontal second difference for all four points is

```fortran
field(1:4, j) - 2 * field(2:5, j) + field(3:6, j)
```

Notice that the first and last **input** sections reach the cold edges.
Only the interior receives new values. To process every interior row
together, replace `j` in this expression with `2:rows-1`.

## Complete the starter

1. In `advance`, identify the output section. Its shape must be
   `(columns - 2, rows - 2)`, where `columns` and `rows` count all points
   along the first and second axes.
2. Generalise the horizontal expression above to any grid width.
   For the vertical second difference, which dimension should you shift?
   Write down the south and north sections before editing the code.
3. Replace the nested loops in `advance` with **one array assignment**.
   Add both weighted second differences to the old centre section.
   Preserve the parentheses and use `&` to continue the expression.
   Remove the unused local counters `i` and `j`.
4. Leave the four boundary assignments, initialisation, array swaps and
   [timed main program](../source-code/exercise-11/skeleton/main.f90)
   unchanged. Read from `field` and write to `updated`.

## Build and check

From the repository root, use the [debug build](building.md#first-build)
first. Check a rectangular grid so that an axis mix-up is easier to detect.

```sh
pixi run build ex11
pixi run python tests/check_cli.py "$PWD/build/debug/bin/ex11"
```

The check includes a 3 × 3 grid with one interior point and a 17 × 41
grid with unequal weights. An array bounds or shape error often means
that you shifted only one endpoint. A wrong value with the right shape
can mean both neighbour sections refer to the same side.

## Measure both versions

Predict whether the array expression will be faster, slower or comparable.
Give a reason. Then build both executables in release mode.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex11_baseline ex11
pixi run python source-code/exercise-11/benchmark.py
```

The baseline compiles the [original explicit loops](../source-code/exercise-06/solution/heat_equation.f90)
with the same release options as your version. Exercise 10's restriction
on automatic loop interchange does not apply here.

The [benchmark](../source-code/python/benchmark_stencil.py) first checks
both complete fields against Python on a small rectangular grid. It then
runs one warm-up and six measured pairs per grid, alternating which
program runs first. The timer covers the time loop, including boundary
assignments and swaps. It excludes initialisation, file I/O and computing
the final maximum. The script checks that the maxima agree for each pair.

| Grid | Loop median (ms) | Array median (ms) | Array time / loop time |
|---|---:|---:|---:|
| 33 × 25 | | | |
| 1025 × 1025 | | | |
| 2049 × 1537 | | | |

A ratio below one favours array syntax. Compare the difference between
the medians with the run-to-run variation. If they are close, repeat
with `--repeats 20`. Does the same version still win? Compare each pair
on the same grid because the number of updates varies across grids.

## Check your reasoning

The [solution](../source-code/exercise-11/solution/heat_equation.f90)
shifts both endpoints of the second subscript for the south and north
sections. All five input sections align by position. The result is a
different array from the input, so no update overwrites a neighbour
that another point still needs.

Array syntax specifies the elementwise computation. A compiler can
combine the operations in one traversal and vectorise it. It can also
materialise intermediate arrays, adding memory traffic. Splitting the
expression into several whole-grid assignments may change this trade-off.
Neither source form guarantees faster code or parallel execution.

To benchmark the supplied solution, run

```sh
pixi run cmake --build --preset release --target ex11_baseline ex11_solution
pixi run python source-code/exercise-11/benchmark.py --solution
```

Run `pixi run test -R ex11` to test both supplied implementations.
After recording your measurements, compare them with the
[sample results and compiler diagnostics](exercise-11-results.md).

Continue with [Exercise 12 — Express independent updates with `do concurrent`](exercise-12.md).
