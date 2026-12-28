# Exercise 1 — Initialise the plate

**Goal** — Translate zero-based grid indices into one-based Fortran
subscripts. Declare a two-dimensional array and use nested `do` loops to
set the temperature at each interior point. Allow about 20 minutes for
the introduction and 20 minutes for the exercise, including checks.

The [heat equation](heat-equation.md) describes how the plate cools. Here
we stop at time zero. We need the initial temperature and the four cold
edges. There is no time loop.

## What you need from Fortran

| Feature | What to know |
|---|---|
| Declarations | With `implicit none`, declare every variable before the first executable statement. Use the supplied `integer` indices and `real(real64)` precision. |
| Array bounds | In `real(real64) :: a(5, 3)`, the first subscript runs from 1 to 5 and the second from 1 to 3. Use parentheses for subscripts. |
| Assignment | `a = 0.0_real64` sets every element. `a(2, 1) = 1.0_real64` changes one element. |
| Counted loops | `do k = 1, 3` visits 1, 2 and 3. Close each loop with `end do`. The inner loop runs in full for every outer iteration. |
| Expressions | Write multiplication explicitly with `*`. The intrinsic `sin` takes radians. Use `0.25_real64` for one quarter. Integer division `1/4` gives zero. |

The starter provides the named constants, scalar variables and output
call. Treat the [shared snapshot writer](../source-code/exercise-16/solution/snapshot_io.f90)
as a supplied tool. You can leave modules, file formats and procedures
for later exercises.

## From grid points to array elements

The mathematical grid counts intervals from the bottom left, starting at
zero. Fortran counts array elements from one by default. In this exercise
`i` and `j` are the **Fortran subscripts** along the horizontal and vertical
axes. Python puts the row first.

Throughout the Fortran exercises, a field is indexed as `(x, y)`, with
`i` and `j` as its subscripts, `nx` and `ny` as its extents, and
`dx` and `dy` as its spacings.

| Point | Python | Fortran |
|---|---|---|
| Bottom left | `field[0, 0]` | `temperature(1, 1)` |
| First interior point | `field[1, 1]` | `temperature(2, 2)` |
| Any point | `field[j-1, i-1]` | `temperature(i, j)` |
| Top right | `field[ny-1, nx-1]` | `temperature(nx, ny)` |

## Complete the starter

Work in [skeleton/main.f90](../source-code/exercise-01/skeleton/main.f90). It will
compile once you add the missing declaration. The supplied assignment
then gives you a cold plate to start from.

1. Declare `temperature` with `nx` points horizontally and `ny` vertically,
   including the edges. Use Fortran's default lower bounds.
2. Identify the first and last **interior** index on each axis. Write two
   nested loops that leave the edges untouched. Make `i` the inner index
   so consecutive writes go to adjacent memory locations in Fortran.
3. Use the horizontal spacing `dx` and vertical spacing `dy` to compute
   coordinates `x` and `y`. How many intervals separate element `(i,j)`
   from the left and bottom edges? Check that your expressions give
   coordinates (0, 0) and (1, 1) at the two opposite corners.
4. At each interior point assign the initial temperature $u(x,y,0)$ below.
   The constant `pi` supplies $\pi$, the circle constant.

$$
u(x,y,0)=\sin(\pi y)\left[\sin(\pi x)+\tfrac14\sin(2\pi x)\right].
$$

## Build and check

Complete the [first build](building.md#first-build) once before starting.
After adding the missing declaration, run these commands from the
repository root in a Bash shell. Each run replaces `build/initial.txt`.

```sh
pixi run build ex01 && (cd build && ./debug/bin/ex01)
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 0 -o build/expected.txt
pixi run compare build/expected.txt build/initial.txt
pixi run visualize build/initial.txt -o build/initial.png
```

If compilation or output fails, stop and fix the error before comparing.
An earlier file may still exist or the new file may be incomplete.
The writer records the time step `dt` in the header. Zero steps tells the
Python tools that the field is still at time zero.

Expect **PASS**. Open `build/initial.png` and check for a warm region
to the left of centre and four cold edges. The centre value alone is
a weak test. It is 1 even if you leave out the second sine term.
On the middle row, Fortran elements `(9,13)` and `(25,13)` should be about
0.9571 and 0.4571 respectively. If they are equal, check the coefficient
of the second sine term and the coordinate used in it.

## Check your reasoning

Compare your code with the [complete solution](../source-code/exercise-01/solution/main.f90).
To run it, replace both occurrences of `ex01` in the first command with
`ex01_solution`. This replaces your snapshot, so compare your own run first.

The horizontal edges of the index range are 1 and `nx`, so the interior
runs from 2 through `nx-1`. There are `i-1` intervals to the left of
column `i`, giving `x = (i-1)*dx`. Likewise `y = (j-1)*dy`.
The loops visit 31 × 23 interior
points. Computing `y` once per row avoids repeating work. Swapping the
loop order while keeping the subscripts correct gives the same values,
but strided writes can slow down larger grids.

Continue with [Exercise 2 — Advance the plate by one time step](exercise-02.md).

## For instructors

Run `pixi run test` from the repository root after configuration to check
the solution against Python and exercise the writer's error handling.

See the [module notes](../source-code/snapshot_io/README.md) for reuse
and error handling in subsequent exercises.
