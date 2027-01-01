# Building the bootcamp exercises

Run commands from the repository root. The examples use Bash. Pixi supplies
GNU Fortran, CMake, Ninja, Python and the Python packages.
The serial exercises need neither OpenMP nor MPI.
When CMake detects Fortran OpenMP it also builds the solutions for Exercises 22–27 and 29–34.
Exercise 28 uses the Exercise 27 solution and an OpenMP calibration program.
OpenMP also enables the [optional heater search](openmp-capstone.md).
The solution target is `heater_search_solution`. Build the starter explicitly
with `pixi run build heater_search`.
Exercises 35–38 require MPI with the Fortran `mpi_f08` module.
The optional automatic parallelisation comparison requires GNU Fortran
16 or later and Linux with `taskset`.

## First build

```sh
pixi install --locked
pixi run configure
pixi run test
```

The default environment sets `FC=gfortran` so CMake selects Pixi's compiler.
If you previously configured with a different compiler, run
`pixi run configure --fresh` once to reset the debug CMake cache.
For other existing presets use, for example, `pixi run cmake --preset release --fresh`.

The test command builds the solutions and test programs, then runs CTest.
Expect 103 tests with OpenMP or 50 without it, plus eight when the MPI
solutions and launcher are available. The serial tests
cover the initial field, both one-step
solutions, time stepping, the heat equation module, command-line options,
type-bound functions, both loop orders, array syntax, `do concurrent`,
field statistics, early stopping, working precision, generic snapshot
interfaces, text and binary checkpoints, restart, elemental functions,
masked array operations, function and subroutine results, snapshot validation
and the writer's response to an invalid destination. The I/O timers
use separate output files in the build tree.

## Work on one exercise

Edit [the starter](../source-code/exercise-01/skeleton/main.f90) and save it.
After each edit, rebuild the target. Run it only if compilation succeeded.

```sh
pixi run build ex01 && (cd build && ./debug/bin/ex01)
```

The starter deliberately lacks an array declaration. The default build
skips starters so that unfinished work cannot block other exercises.
To build the supplied solution instead, use `pixi run build ex01_solution`.
Both programs write `initial.txt` in their working directory.

**A passing test suite checks the supplied solution.** To check your own
program, follow the comparison instructions for [Exercise 1](exercise-01.md#build-and-check),
[Exercise 2](exercise-02.md#build-and-check), [Exercise 3](exercise-03.md#build-and-check),
[Exercise 4](exercise-04.md#build-and-check), [Exercise 5](exercise-05.md#build-and-check),
[Exercise 6](exercise-06.md#build-and-check), [Exercise 7](exercise-07.md#build-and-check),
[Exercise 8](exercise-08.md#build-and-check), [Exercise 9](exercise-09.md#build-and-check),
[Exercise 10](exercise-10.md#build-and-check), [Exercise 11](exercise-11.md#build-and-check),
[Exercise 12](exercise-12.md#build-and-check), [Exercise 13](exercise-13.md#build-and-check),
[Exercise 14](exercise-14.md#build-and-check), [Exercise 15](exercise-15.md#build-and-check),
[Exercise 16](exercise-16.md#build-and-check), [Exercise 17](exercise-17.md#build-and-check),
[Exercise 18](exercise-18.md#build-and-check), [Exercise 19](exercise-19.md#build-and-check),
[Exercise 20](exercise-20.md#build-and-check), [Exercise 21](exercise-21.md#build-and-check),
[Exercise 22](exercise-22.md#build-and-check), [Exercise 23](exercise-23.md#build-and-check),
[Exercise 24](exercise-24.md#build-and-check), [Exercise 25](exercise-25.md#build-and-check),
[Exercise 26](exercise-26.md#build-and-check), [Exercise 27](exercise-27.md#build-and-check),
[Exercise 28](exercise-28.md#build-and-check), [Exercise 29](exercise-29.md#build-and-check),
[Exercise 30](exercise-30.md#build-and-check), [Exercise 31](exercise-31.md#build-and-check),
[Exercise 32](exercise-32.md#build-and-check), [Exercise 33](exercise-33.md#build-and-check)
[Exercise 34](exercise-34.md#build-and-check), [Exercise 35](exercise-35.md#build-and-check),
[Exercise 36](exercise-36.md#build-and-check), [Exercise 37](exercise-37.md#build-and-check)
or [Exercise 38](exercise-38.md#build-and-check).
Use `pixi run test -R ex01` to rerun just the solution comparison.

## Building and launching MPI exercises

The default Pixi environment includes MPICH on Linux and macOS. On Windows,
use the Linux environment in WSL for MPI. The native Windows environment
still supports the earlier exercises. If you already have a build, refresh
it after installing the updated environment.

```sh
pixi install --locked
pixi run configure --fresh
pixi run build ex35_solution
pixi run mpi 2 ./build/debug/bin/ex35_solution
pixi run test -R '^ex35_'
```

The `mpi` task runs `mpiexec -n` with the process count and executable you
supply. Keep the launcher and MPI libraries from the same installation.
CMake uses the MPI compiler wrapper to discover the settings for
`MPI::MPI_Fortran`. Only MPI targets link to it. If CMake skips exercise 35,
check that `mpifort` is available and its `mpi_f08` module is compatible with
the selected compiler. To deliberately skip MPI discovery, configure with
`-DCMAKE_DISABLE_FIND_PACKAGE_MPI=ON`.

For the [system environment](#using-a-system-or-cluster-compiler), load a
matching compiler and MPI installation before configuring. Use the site's
launcher inside a compute allocation. CTest uses CMake's `MPIEXEC_EXECUTABLE`
and `MPIEXEC_NUMPROC_FLAG` settings for the one- and two-process tests.

## Using CMake directly

Use `pixi shell` to access the installed tools, or use your own Fortran
2018 compiler, CMake
3.22 or later, Ninja 1.10 or later, and Python 3.9 or later with NumPy.
Matplotlib is needed only for plots. To reproduce the debug workflow,
run

```sh
cmake --preset debug
cmake --build --preset debug --target ex01_solution
cmake --build --preset debug
ctest --preset debug
```

The build without a target also compiles the test program. CTest alone
does not rebuild executables. To compile without Python, configure with
`-DBUILD_TESTING=OFF` and skip CTest. Set it back to `ON` to restore tests.

| Preset | Executables | Use |
|---|---|---|
| `debug` | `build/debug/bin/` | Development with runtime checks |
| `release` | `build/release/bin/` | Timing optimized code |
| `profile` | `build/profile/bin/` | Profiling optimized code with debug symbols |

Use the same preset name for configuration, build and test. For example,

```sh
cmake --preset release
cmake --build --preset release
ctest --preset release
```

With GNU Fortran, debug builds enable bounds and other runtime checks
and trap invalid floating-point operations, division by zero and overflow.
These checks can distort timings. Release and profile builds use `-O3`.
Other compiler families use their CMake defaults.
The [Debug and Release benchmark](exercise-10-builds.md) measures the
effect of switching presets on the same serial heat solver.
For a [GNU versus Intel Release comparison](exercise-10-compilers.md),
use the optional `intel` Pixi environment on Linux x86-64 and a separate
build directory for `ifx`.

## Using a system or cluster compiler

The `system` environment provides the same build and Python tools without
installing a compiler or setting `FC`. From a shell outside the default Pixi
environment, load your compiler module or set `FC` to the desired compiler.
Keep its build directory separate because CMake caches the compiler and
Fortran module files can be incompatible between compiler versions.

```sh
pixi install --locked -e system
pixi run -e system cmake -S . -B build/system -G Ninja -DCMAKE_BUILD_TYPE=Debug
pixi run -e system cmake --build build/system
pixi run -e system ctest --test-dir build/system --output-on-failure
```
