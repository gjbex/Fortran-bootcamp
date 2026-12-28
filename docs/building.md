# Building the bootcamp exercises

Run commands from the repository root. The examples use Bash. Pixi supplies
CMake, Ninja, Python and the Python packages. Install a Fortran 2018 compiler
separately or load the compiler module on your cluster before configuring.
The serial exercises need neither OpenMP nor MPI.

## First build

```sh
pixi install --locked
pixi run configure
pixi run test
```

The last command builds the solutions and test programs, then runs CTest.
Expect three passing tests for the initial field, snapshot validation and
the writer's response to an invalid destination. Each test runs in a fresh
directory, so existing snapshots cannot affect the result.

## Work on one exercise

Edit [the starter](../source-code/exercise-01/skeleton.f90) and save it.
After each edit, rebuild the target. Run it only if compilation succeeded.

```sh
pixi run build ex01 && (cd build && ./debug/bin/ex01)
```

The starter deliberately lacks an array declaration. The default build
skips starters so that unfinished work cannot block other exercises.
To build the supplied solution instead, use `pixi run build ex01_solution`.
Both programs write `initial.txt` in their working directory.

**A passing test suite checks the supplied solution.** To check your own
program, follow the [Exercise 1 comparison](exercise-01.md#build-and-check).
Use `pixi run test -R ex01` to rerun just the solution comparison.

## Using CMake directly

Use `pixi shell` to access the installed tools, or use your own CMake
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

CMake remembers the compiler in each build directory. To try another
compiler, use a separate directory. For example, with GNU Fortran,

```sh
FC=gfortran cmake -S . -B build/gnu -G Ninja -DCMAKE_BUILD_TYPE=Debug
cmake --build build/gnu
ctest --test-dir build/gnu --output-on-failure
```
