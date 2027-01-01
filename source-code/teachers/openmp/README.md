# Starting point for teaching OpenMP

Start with [main.f90](main.f90) and [heat_equation.f90](heat_equation.f90).
They form the complete serial solver from Exercise 21. The time loop calls
`advance(phi_old, phi, rx, ry)` and swaps the two allocations.

For the first live edit, open [starter/heat_equation.f90](starter/heat_equation.f90).
Exercise 22 keeps the same [driver](starter/main.f90) and subroutine
arguments. The starter drops `pure` from `advance` and marks the loop
to parallelise. It runs serially until you add the directives.

Both programs use the same local modules. `simulation_config.f90` defines
the parameters and stencil weights. `arguments.f90` and `command_line.f90`
parse the options. `snapshot_io.f90` and `snapshot_records.f90` handle
the text snapshots.

## Build and compare

Use CMake 3.22 or later, Ninja and a Fortran 2018 compiler with OpenMP.
Run from this directory in a shell with those tools available.

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
./build/serial --nx 33 --ny 25 --dt 0.0001 --steps 100 -o build/serial.txt
OMP_NUM_THREADS=2 ./build/stencil --nx 33 --ny 25 --dt 0.0001 --steps 100 -o build/stencil.txt
```

Both runs should report a maximum of about 0.870352 at time 0.01.
Repeat the second run after adding the directives. Check that the field
is unchanged before comparing timings on a larger grid.

Source: [Fortran Bootcamp](https://github.com/gjbex/Fortran-bootcamp),
Exercises 9, 16, 21 and 22 and shared modules, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
