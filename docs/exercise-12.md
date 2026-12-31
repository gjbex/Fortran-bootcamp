# Exercise 12 — Express independent updates with `do concurrent`

**Goal** — Decide which iterations of the solver can run in any order,
express that independence in Fortran and compare three implementations
of the same five-point stencil. Allow 20 minutes for the introduction and
20 minutes for the experiment.

## Can two updates interfere?

Consider two adjacent interior points, `(i,j)` and `(i+1,j)`. The first
subscript is the horizontal index and the second is the vertical index.
Each iteration reads the old centre and its four neighbours from `phi_old`
and writes one element of `phi`.

| Iteration | Two of the input values it reads | Element it writes |
|---|---|---|
| `(i,j)` | `phi_old(i,j)`, `phi_old(i+1,j)` | `phi(i,j)` |
| `(i+1,j)` | `phi_old(i,j)`, `phi_old(i+1,j)` | `phi(i+1,j)` |

Both iterations can read the same input. They write distinct results,
and neither reads a result produced by the other. Would this reasoning
still hold if the two iterations updated `phi_old` in place? What about
two consecutive iterations of the time loop?

## Minimum Fortran features

A `do concurrent` construct tells the compiler that the iterations can
execute in any order. For example, to square every element of a
two-dimensional input array `a` into a separate array `b` of the same
shape, use

```fortran
do concurrent (integer :: i = 1:size(a, 1), j = 1:size(a, 2))
    b(i, j) = a(i, j)**2
end do
```

- Each range uses a colon and includes both endpoints. A single construct
  covers every combination of the index values.
- The `integer ::` in the header declares both indices inside the
  construct. They need no declarations outside it.
- The order of the index specifications does not prescribe a traversal
  order. The compiler may execute iterations sequentially, use vector
  instructions or distribute work across threads. No speedup is guaranteed.
- You are responsible for iteration independence. A compiler can accept
  code with a hidden dependency. Even a passing test cannot prove that
  all execution orders are safe.

## Complete the starter

Open [skeleton/heat_equation.f90](../source-code/exercise-12/skeleton/heat_equation.f90).
It starts with the first-index-inner loops from Exercise 6.

1. In `advance`, replace the two spatial loops with one two-index
   `do concurrent`. Declare `i` and `j` in its header and remove their
   declarations from the procedure's declaration section.
2. Select only the interior. Use `nx` for the first dimension and
   `ny` for the second. Preserve the scalar stencil expression and all
   four boundary assignments.
3. Keep the initialisation loops, [main program](../source-code/exercise-12/skeleton/main.f90),
   timer and array swaps unchanged. Explain why the swap must occur
   after every point of the current step is complete.

## Build and check

From the repository root in Bash, use the [debug build](building.md#first-build)
to check bounds and compare the complete field with Python.

```sh
pixi run build ex12
pixi run python tests/check_cli.py "$PWD/build/debug/bin/ex12"
```

The original loops also pass this test. Inspect the source to confirm
that your change expresses independence and still reads only `phi_old`.
The 3 × 3 test has exactly one interior point. The 17 × 41 test helps
expose swapped bounds.

## Compare the three implementations

Before timing, predict whether the compiler can discover the same
independence in all three versions. Use the same release build for each.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex12_baseline ex12_array ex12
pixi run python source-code/exercise-12/benchmark.py
```

| Executable | Implementation of one time step |
|---|---|
| `ex12_baseline` | [Explicit loops](../source-code/exercise-06/solution/heat_equation.f90), first subscript varying fastest |
| `ex12_array` | [Array sections](../source-code/exercise-11/solution/heat_equation.f90) from Exercise 11 |
| `ex12` | Your `do concurrent` implementation |

The [benchmark](../source-code/python/benchmark_stencil.py) checks all
three fields against Python before timing. Each measured round runs
each program once. After a warm-up, the six default rounds use all six
possible execution orders. The timer includes the stencil, boundaries
and swaps. It excludes initialisation, file I/O and the final maximum.
The benchmark checks the three maxima in each round.

Record median times in milliseconds. Use the same grid when comparing
implementations because the number of time steps varies across grids.

| Grid | Steps | Explicit loops | Array syntax | `do concurrent` |
|---|---:|---:|---:|---:|
| 33 × 25 | 30,000 | | | |
| 1025 × 1025 | 20 | | | |
| 2049 × 1537 | 8 | | | |

The script divides each alternative's median time by the explicit-loop
median. A ratio below one favours that alternative. How often did it
actually beat the baseline in the same round? If the differences are
small, repeat with `--repeats 24` and check whether your conclusion holds.

## Check your reasoning

In-place updates would overwrite values that neighbours still need.
Successive time steps also depend on each other because one step's
output becomes the next step's input. Only the spatial updates within
one step are independent here. That distinction will matter for OpenMP.

Compare your code with the [solution](../source-code/exercise-12/solution/heat_equation.f90).
To run the completed experiment and the three supplied numerical checks,
use

```sh
pixi run cmake --build --preset release --target ex12_baseline ex12_array ex12_solution
pixi run python source-code/exercise-12/benchmark.py --solution
pixi run test -R ex12
```

Compare your measurements with the [sample results and compiler diagnostics](exercise-12-results.md).
Use the [compiler report guide](compiler-reports.md) to check which
optimisations your compiler applied to the stencil.

Continue with [Exercise 13 — Summarise a saved temperature field](exercise-13.md).
