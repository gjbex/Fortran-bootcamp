# Starting point for teaching MPI

Start from the same serial solver as the OpenMP class. The MPI track
distributes the plate among processes and needs no OpenMP support.

| Target | Where to start | What to show |
|---|---|---|
| `serial` | [main.f90](main.f90) and [heat_equation.f90](heat_equation.f90) | Exercise 21 solver. Trace the call to `advance(phi_old, phi, rx, ry)` and the allocation swap. Which rows will need data from a neighbour? |
| `ranks` | [starter/main.f90](starter/main.f90) | Exercise 35 starter. Each process prints the same placeholders until you implement the MPI calls. |
| `gather_initial` | [gather/main.f90](gather/main.f90) and [gather/domain_decomposition.f90](gather/domain_decomposition.f90) | Working Exercise 38 solution. Each rank initialises its strip in `phi`. Rank zero gathers the owned rows into `phi_global`. |

The solver and gather example share the local parameter type
(`simulation_config.f90`), parser (`arguments.f90`, `command_line.f90`)
and snapshot writer (`snapshot_io.f90`, `snapshot_records.f90`).
The ranks starter needs only the MPI library.

## Build and run

Use CMake 3.22 or later, Ninja, a Fortran 2018 compiler
and a compatible MPI installation with `mpi_f08`. Run from this directory.

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
mpiexec -n 2 ./build/ranks
./build/serial --nx 33 --ny 25 --dt 0.0001 --steps 0 -o build/serial.txt
mpiexec -n 3 ./build/gather_initial --nx 33 --ny 25 --dt 0.0001 --steps 0 -o build/distributed.txt
```

The starter prints `Rank -1 of 0 on unknown` twice. The last two commands
produce the same initial plate. Ask how three ranks divide 23 interior
rows and why neither ghost row belongs in the send buffer. The gather
example accepts only zero steps. Use the serial solver for a reference
when adding distributed time stepping.

Source: [Fortran Bootcamp](https://github.com/gjbex/Fortran-bootcamp),
Exercises 9, 16, 21, 35, 37 and 38 and shared modules,
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
