# Exercise 20 — Hold part of the plate at a fixed temperature

**20 minutes of teaching and 20 minutes of practice.** Build a logical
mask once, use it to impose an internal boundary condition and measure
the maximum temperature outside the heater.

## Predict the mask

Read the [fixed-temperature model](heat-equation.md#a-fixed-temperature-region-inside-the-plate).
The heater covers the middle quarter of the plate in the x direction
and the middle half in the y direction. Its temperature is 1.5. Include
points on the perimeter. Keep the four outer edges at zero.

On a 9 × 5 grid, the x coordinates range from 0 to 1 in steps of 1/8.
The y spacing is 1/4. The diagram shows the grid from top to bottom.
Each `H` is a heater point, each `.` is a free point and each `0`
is a cold edge point.

```text
0 0 0 0 0 0 0 0 0
0 . . H H H . . 0
0 . . H H H . . 0
0 . . H H H . . 0
0 0 0 0 0 0 0 0 0
```

Which one-based indices select the nine heater points? Why would
testing only the maximum of the whole plate tell you very little
about the progress of the simulation?

## Your task

Edit [skeleton/main.f90](../source-code/exercise-20/skeleton/main.f90).
The starter uses the [Exercise 15 stencil](../source-code/exercise-15/solution/heat_equation.f90)
and the [Exercise 14 stopping test](exercise-14.md). It initially solves
the original cold-edge problem. This exercise starts from the initial
field and writes a final text snapshot. It does not use checkpoints.

1. Declare the named constant `heater_temperature = 1.5_wp`. In the
   supplied loops set `heater_mask(i, j)` to true for points with
   `0.375 <= x <= 0.625` and `0.25 <= y <= 0.75`. In Fortran write
   each comparison separately and combine the four with `.and.`.
   The supplied coordinates already account for one-based indexing.
2. Use `any(heater_mask)` to detect an empty mask. Stop with a diagnostic
   mentioning the heater if the grid misses the rectangle.
3. Initialise the field using `merge(true_value, false_value, mask)`.
   It selects the first value wherever the mask is true and the second
   elsewhere. Use the fixed temperature and the original field as the
   two sources. The scalar set point applies to all selected elements.
4. After each call to `advance`, use a masked assignment of the form
   `where (mask) array = value`. Change only heater points in the new
   field, before calculating the rate or swapping arrays.
5. Use `maxval` with its `mask=` argument to find the largest temperature
   outside the heater. The logical expression `.not. heater_mask` includes
   the cold edges, so at least one value always participates.

## Build and check

Run from the repository root. Start with zero updates so you can
check the mask independently of the stencil.

```sh
pixi run build ex20 ex20_single
mkdir -p build/ex20
./build/debug/bin/ex20 --nx 9 --ny 5 --dt 0.001 --steps 0 -o build/ex20/initial.txt
cat build/ex20/initial.txt
```

Expect columns 4 through 6 and rows 2 through 4 to contain 1.5.
Next, compare the whole plate with the Python reference. Supply
`--heater` to Python only. The Fortran exercise always uses the heater.

```sh
opts="--nx 33 --ny 25 --dt 0.0001 --steps 100"
./build/debug/bin/ex20 $opts -o build/ex20/plate.txt
pixi run solve $opts --heater -o build/ex20/reference.txt
pixi run compare build/ex20/reference.txt build/ex20/plate.txt
pixi run visualize build/ex20/plate.txt -o build/ex20/plate.png
pixi run python tests/check_heater.py ./build/debug/bin/ex20 ./build/debug/bin/ex20_single
```

The rectangle now covers 9 columns and 13 rows, or **117 points**.
The largest temperature outside it should be about **1.356174**.
Try omitting `--heater` in a separate Python run and visualising the
difference. How far has the influence of the heater spread?

### Check the order of operations

```sh
./build/debug/bin/ex20 --nx 3 --ny 3 --dt 0.01 --steps 10 --tolerance 0.1
```

The centre is the only interior point and lies in the heater. All nine
values are fixed. The stencil tries to cool the centre, but after
restoring the set point the maximum rate is zero. Expect a stop after
one update. What happens if you move the masked assignment below the
rate calculation?

Compare with [solution/main.f90](../source-code/exercise-20/solution/main.f90).
Run `pixi run test -R ex20` to check the supplied solutions.

## Optional extension — Two branches of a mask

Replace the initial `merge` assignment with a `where` construct.
For this experiment, halve the original temperature outside the heater.

```fortran
where (heater_mask)
    temperature = heater_temperature
elsewhere
    temperature = 0.5_wp * temperature
end where
```

Check the result at step zero. The heater stays fixed and cold edges
remain zero. Restore the original initial condition before comparing
with Python.

The mask costs one logical value per grid point. Reusing the stencil
also means computing some updates that are immediately overwritten.
For a large heater, compare this approach with skipping those points
inside the stencil loop. The extra branch can affect vectorisation,
so measure before deciding which implementation to keep.

Continue with [Exercise 21](exercise-21.md) to compare an array-valued
function and a subroutine for the original time step.
