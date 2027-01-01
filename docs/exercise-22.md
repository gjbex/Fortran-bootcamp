# Exercise 22 — Share the interior stencil with OpenMP

**20 minutes of teaching and 20 minutes of practice.** Divide the rows
of the plate among CPU threads. Check the field against a serial run,
then compare your choice of parallel region with
[automatic parallelisation](do-concurrent-openmp.md).

## Which loop can we share?

For one update, every interior point reads five values from `phi_old`
and writes one element of `phi`. With two separate arrays, no
iteration consumes another iteration's output. Threads can therefore
work on different rows of the same output grid.

Keep the four boundary assignments serial. Share the outer `j` loop
over rows and keep the inner `i` loop over contiguous elements within
each row. The time loop stays serial because the next update requires
the entire preceding result.

For example, consider 12 interior rows and three threads. One possible
static assignment of the Fortran row indices is

| Thread | Interior rows | Work in each row |
|---:|---|---|
| 0 | 2–5 | All interior columns |
| 1 | 6–9 | All interior columns |
| 2 | 10–13 | All interior columns |

How can thread 0 safely read row 6 while thread 1 computes row 6?
Identify the array used by each thread for that operation.

## Your task

Start from the [Exercise 21 serial solver](exercise-21.md). The starter
keeps `call advance(phi_old, phi, rx, ry)` and drops `pure` from
`advance` in preparation for the parallel region.
The [driver](../source-code/exercise-22/skeleton/main.f90) is supplied.
Edit only [skeleton/heat_equation.f90](../source-code/exercise-22/skeleton/heat_equation.f90).
The unmodified starter compiles and computes the correct answer serially.

1. In `advance`, place `!$omp parallel do` immediately before the
   outer interior loop. Close the construct with `!$omp end parallel do`
   after its matching `end do`. The combined directive creates a team
   and distributes the loop iterations among its threads.
2. Add `default(none)` to the opening directive. Explicitly classify
   the two arrays, grid dimensions and stencil weights with `shared(...)`.
   Threads share the output array safely because they write disjoint
   elements. A private copy would leave the caller without the result.
3. The associated loop variable `j` is private automatically. Write
   `private(i)` to make the inner counter's role explicit. Each thread
   advances its own counter.
4. Add `schedule(static)` to assign approximately equal blocks of rows
   with little scheduling overhead. Each row has the same number of
   stencil updates. To continue a directive, end the line with `&`
   and start the next line with `!$omp&`.

Leave the initialisation and array swaps unchanged. At the end of the
parallel region all threads must finish before the caller can exchange
the grids. This version enters a parallel region once per time step.
The runtime can reuse worker threads between regions.

## Build and check

CMake enables OpenMP only for the Exercise 22 targets. With GNU
Fortran it supplies `-fopenmp`. A compiler that ignores the directives
can still produce the right field, so verify both the numbers and the
team size.

```sh
pixi run configure
pixi run build ex21_solution ex22
mkdir -p build/ex22
opts="--nx 513 --ny 385 --dt 1e-6 --steps 7"
./build/debug/bin/ex21_solution $opts -o build/ex22/serial.txt
OMP_NUM_THREADS=4 OMP_DYNAMIC=false OMP_DISPLAY_AFFINITY=true \
    ./build/debug/bin/ex22 $opts -o build/ex22/openmp.txt
pixi run compare build/ex22/serial.txt build/ex22/openmp.txt
```

With the bootcamp GNU runtime, expect four affinity lines and a passing
comparison. `OMP_NUM_THREADS` requests a team size, `OMP_DYNAMIC=false`
disables dynamic team adjustment and `OMP_DISPLAY_AFFINITY=true`
shows where each thread can run. Multiple workers can have the same
allowed CPU list until you bind them.

Compare the [solution module](../source-code/exercise-22/solution/heat_equation.f90)
and [driver](../source-code/exercise-22/solution/main.f90) with your work.
Run `pixi run test -R ex22` for the supplied solution at 1, 2 and 4 threads.

## Compare with automatic parallelisation

The [benchmark](../source-code/exercise-22/benchmark.py) uses the
[shared timing script](../source-code/exercise-12/benchmark_auto.py).
This comparison requires Linux, `taskset` and GNU Fortran 16 or newer.
The OpenMP exercise itself can also be built without GNU's automatic
parallelisation feature.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_solution ex12_auto_loops ex12_auto ex22
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-22/benchmark.py --cpus 0 2 4 6 --repeats 6
```

Replace the example IDs with one available logical CPU per physical
core. Supply at least two. The script tests 1, 2, 4 and 8 threads
up to the number supplied, plus the full list if its length differs.
It checks each field against Python and verifies multi-thread affinity
before timing. If the starter reports no team, check the directives
and rebuild the **release** executable.

| Target | Question |
|---|---|
| `ex21_solution` | How fast are the serial nested loops? |
| `ex12_auto_loops` | What happens when GNU Fortran parallelises those loops? |
| `ex12_auto` | Does the compiler do better with `do concurrent`? |
| `ex22` or `ex22_solution` | What happens when we explicitly distribute just the interior rows? |

All four drivers call `advance(phi_old, phi, rx, ry)` and reuse the
same two allocations. The automatic builds enable the compiler's
parallelisation pass on the whole numerical module, so it can also
parallelise boundary assignments.

Compare equal thread counts on each grid. Divide the serial median by
the parallel median to get speedup. Divide that speedup by the number
of threads to get parallel efficiency. Can adding threads increase
speedup while reducing efficiency? Where did the choice to keep the
boundary assignments serial help?

See the [measured results and solution commands](exercise-22-results.md).
As a follow-up, predict what would change if one parallel region
enclosed the entire time loop. Which operations would require
synchronisation and which would need to happen just once per step?

Test your prediction in [Exercise 23](exercise-23.md).
