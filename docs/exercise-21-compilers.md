# Exercise 21 — Does the choice of interface depend on the compiler?

On the largest plate, changing from an array-valued function to a subroutine
cut the Intel build's median time from **82.0 to 34.7 ms**. With GNU Fortran
the same change took the median from **33.0 to 34.2 ms**. The second run
showed a similar pattern. The large gap between compilers seen in the
[Exercise 10 comparison](exercise-10-compilers.md) narrowed substantially
when the caller supplied the output array.

> **These results apply only to the tested machine, builds and workload.**
> Compiler versions and flags, array shapes, memory hierarchy, virtualisation
> and system load can change the outcome. Repeat the experiment before
> choosing an interface for another application.

## Four builds, one stencil

[Exercise 21](exercise-21.md) changes how the next field reaches the caller.
Both implementations use double precision, the same serial five-point stencil
and the first array index in the inner loop.

| Target | Interface | Source |
|---|---|---|
| `ex21_baseline` | `next_temperature(:, :) = advance(temperature, rx, ry)` | [Function](../source-code/exercise-06/solution/heat_equation.f90) |
| `ex21_solution` | `call advance(temperature, next_temperature, rx, ry)` | [Subroutine](../source-code/exercise-21/solution/heat_equation.f90) |

Here `temperature` holds the old field, `next_temperature` receives the
new field, and `rx` and `ry` are the horizontal and vertical stencil weights.
The timer covers the calls, boundary writes and buffer swaps. It excludes
initial allocation, initialisation, output and the final maximum.

The machine was an Intel Core i7-11800H running Linux under WSL2. Both
GNU Fortran 16.2.0 and Intel Fortran 2026.3.0 used CMake Release builds
with `-O3`. Exercise 21 allows loop interchange for both compilers.
The four programs ran one at a time on logical CPU 2 with a 128 MiB
soft stack limit. This accommodates the [stack issue seen in Exercise 10](exercise-10-compilers.md#why-does-the-stack-limit-matter).

## Time per simulation

Each cell gives the median time in milliseconds over 24 rounds, followed
by the observed minimum and maximum. Compare entries within a row.
The step counts and time steps differ across grids.

| Grid | Steps | Time step | GNU function | GNU subroutine | Intel function | Intel subroutine |
|---|---:|---:|---:|---:|---:|---:|
| 33 × 25 | 30,000 | 1e-6 | 19.205 (16.920–27.451) | 20.074 (16.794–29.681) | 32.016 (26.046–50.627) | 23.345 (19.940–31.130) |
| 1025 × 1025 | 20 | 1e-7 | 22.186 (18.956–31.548) | 21.468 (19.105–28.626) | 51.764 (45.511–58.210) | 24.204 (20.799–32.478) |
| 2049 × 1537 | 8 | 5e-8 | 32.989 (29.721–42.196) | 34.160 (30.794–41.683) | 81.989 (69.865–94.164) | 34.731 (32.381–42.134) |

On the largest grid the Intel function took 2.49 times the GNU function's
median time. For the subroutine that ratio was 1.02. On the repeat run
the corresponding ratios were 2.50 and 1.05.

## Did the interface effect repeat?

Each ratio divides the subroutine median by the function median for the
same compiler. Below one favours the subroutine. Wins count rounds in which
the subroutine finished faster than the function.

| Compiler | Grid | Run 1 ratio | Wins | Run 2 ratio | Wins |
|---|---|---:|---:|---:|---:|
| gfortran | 33 × 25 | 1.045 | 8/24 | 0.958 | 14/24 |
| gfortran | 1025 × 1025 | 0.968 | 12/24 | 1.009 | 11/24 |
| gfortran | 2049 × 1537 | 1.036 | 7/24 | 1.023 | 12/24 |
| ifx | 33 × 25 | 0.729 | 22/24 | 0.706 | 22/24 |
| ifx | 1025 × 1025 | 0.468 | 24/24 | 0.491 | 24/24 |
| ifx | 2049 × 1537 | 0.424 | 24/24 | 0.430 | 24/24 |

GNU's median changed by less than 5% in every case. The winning interface
changed between runs on two grids. Intel's subroutine reduced median time
by 27–29% on the smallest grid and by 51–58% on the larger grids.

## Look for an extra copy

The [earlier GNU diagnostics](exercise-21-results.md) show how to trace
the function result to the caller's storage. For the Intel executables
tested here, inspect the instructions following the call to `advance` in
the main program. On Linux with GNU binutils, use

```sh
for target in ex21_baseline ex21_solution; do
    objdump -d --no-show-raw-insn "build/ifx-release/bin/$target" |
        grep -i -m1 -A90 'call.*<.*advance'
done
```

In the Intel function caller, the code after `advance` includes a copy
loop with a path calling `_intel_fast_memcpy`. In the subroutine caller
the code proceeds directly to buffer management. An extra read and write
of a complete field per step could explain why the interface matters more
on large plates. The disassembly shows the available code paths. It does
not measure how much time was spent copying.

The [optimisation experiment](exercise-21-optimisations.md) checks whether
the copy survives interprocedural optimisation and host-specific code generation.

## Reproduce the experiment

From the repository root on Linux x86-64, use separate build directories.
The optional Intel Pixi environment supplies `ifx`.

```sh
pixi install --locked
pixi install --locked -e intel
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_baseline ex21_solution
pixi run -e intel cmake -S . -B build/ifx-release -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_Fortran_COMPILER=ifx \
    -DCMAKE_DISABLE_FIND_PACKAGE_MPI=ON -DBUILD_TESTING=OFF
pixi run -e intel cmake --build build/ifx-release --target ex21_baseline ex21_solution
pixi run taskset -c 2 python source-code/exercise-21/benchmark.py --compilers --repeats 24
```

Choose an available CPU or omit `taskset -c 2`. Repeat the final command
for a second run. The [benchmark](../source-code/python/benchmark_stencil.py)
checks all four complete fields against Python on a 17 × 41 grid after
seven steps. It then discards one warm-up per executable per grid and
checks the four final maxima each round. All checks passed in both runs.

The default for `--compilers` in Exercise 21 is 24 rounds. Each of the
24 possible execution orders occurs once, so every executable runs first,
second, third and fourth equally often.
