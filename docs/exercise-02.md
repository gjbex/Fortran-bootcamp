# Exercise 2 — Advance the plate by one time step

**Goal** — Use a point and its four neighbours to compute a new
temperature. Explain why the result should be independent of the order
in which you visit the points. Allow 20 minutes for the introduction
and 20 minutes for implementation and checks.

The [starter](../source-code/exercise-02/skeleton/main.f90) includes the
initialisation from [Exercise 1](exercise-01.md). It recreates the initial
field in memory, so you need no input file. Keep the 33 × 25 grid, the
time step `dt = 0.0001` and the four cold edges. Take exactly one step.

## Which values do you need?

At Fortran subscripts `(i,j)`, the first index runs horizontally and the
second vertically. This five-point pattern is called a **stencil**.

```text
                  north (i,j+1)
                        |
west (i-1,j) — centre (i,j) — east (i+1,j)
                        |
                  south (i,j-1)
```

Let $C$ be the old centre temperature and $W$, $E$, $S$ and $N$ the old
temperatures to the west, east, south and north. The horizontal and
vertical spacings are $\Delta x$ (`dx`) and $\Delta y$ (`dy`). For a time
step $\Delta t$ (`dt`), the [heat equation update](heat-equation.md#one-time-step)
gives the new centre temperature $C_{\mathrm{new}}$.

$$
r_x = \frac{\Delta t}{(\Delta x)^2}, \qquad
r_y = \frac{\Delta t}{(\Delta y)^2}
$$

$$
C_{\mathrm{new}} = C + r_x(W - 2C + E) + r_y(S - 2C + N).
$$

The weights $r_x$ and $r_y$ differ because the same unit length contains
32 horizontal intervals and 24 vertical intervals. Check that their sum
is at most one half, the [stability limit](heat-equation.md#choosing-a-stable-time-step).

**Before coding**, imagine overwriting `temperature(2,2)` with its new
value. When you visit `(3,2)`, which of its five inputs has already changed?
Would reversing the inner loop fix the problem?

## What you need from Fortran

| Feature | Use in this exercise |
|---|---|
| Named constants | A declaration such as `real(real64), parameter :: width = 2 * dx` defines a value that cannot change during execution. |
| Exponentiation | `dx**2` squares the spacing. The operator `^` is not Fortran exponentiation. |
| Subscript expressions | `temperature(i-1, j)` reads the neighbour to the left. At `i = 2` this reads the boundary. |
| Line continuation | End an unfinished line with `&` and continue the expression on the next line. |

## Complete the starter

1. Run the commands below once before editing. The starter writes an
   all-zero field, so the first comparison should **FAIL**.
2. Declare `rx` and `ry` using the supplied spacings and time step.
   Check your expressions against the values 0.1024 and 0.0576.
3. After the initialisation loops, add a second pair of nested loops.
   Visit only the interior points, with `i` varying fastest. Read all
   five values from `temperature` and write one value to
   `next_temperature(i,j)`. The starter already sets the edges to zero.
4. Leave the supplied output call in place. Rebuild, run and compare.

## Build and check

Complete the [first build](building.md#first-build) once. Run these
commands from the repository root in Bash. Stop if compilation or
execution fails to avoid comparing an old file.

```sh
pixi run build ex02 && (cd build && ./debug/bin/ex02)
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 1 -o build/expected-01.txt
pixi run compare build/expected-01.txt build/step-01.txt
pixi run visualize build/expected-01.txt build/step-01.txt -o build/difference-01.png
```

Expect **PASS** after completing the update. The centre at `(17,13)`
falls from 1 to about 0.99802828. The maximum falls from about 1.100656
to 1.097965. A temperature plot alone can easily hide such a small change.

In the difference plot, red means your result is warmer than Python's
and blue means cooler. Read the colour bar because the scale adjusts to
the largest difference. If the centre stays at 1, check which array you
wrote. If the error changes when you reverse a loop, check whether you
read any newly computed values.

## Check your reasoning

At `(3,2)`, the west neighbour is `(2,2)`. Updating in place would use
its new value. Reversing the loop would introduce the same problem on
the east side. Separate arrays let every point use the same old field.
This independence will let us distribute the work across OpenMP threads.

Compare your implementation with the [complete solution](../source-code/exercise-02/solution/main.f90).
It keeps the update in the main program. One step needs no time loop
and no copy back into the original array. To run the solution, replace
both occurrences of `ex02` in the first command with `ex02_solution`.
This overwrites `build/step-01.txt`. To test the supplied solution in
isolation, run `pixi run test -R ex02`.

Continue with [Exercise 3 — Encapsulate the initialisation](exercise-03.md).
