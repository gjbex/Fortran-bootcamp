# Exercise 27 — Vectorise the inner loop with OpenMP SIMD

**20 minutes of teaching and 20 minutes of practice.** Start with the
[fused stencil from Exercise 26](exercise-26.md). Give the compiler
explicit information about which iterations can run together, check
the generated code and measure whether the directives helped.

## Two levels of parallelism

OpenMP `do schedule(static)` distributes rows among threads. Within a
row, a single thread can use one instruction on several data elements
at once. This is **single instruction, multiple data** (SIMD). Each
position in a vector is called a lane. The `simd` directive applies to
the loop immediately following it and creates no new team.

Take two consecutive interior points `(i,j)` and `(i+1,j)`, where
`i` is the horizontal index and `j` is the row. They read some of the
same neighbours from `phi_old`, but each writes a distinct element of
`phi`. Both reads use the old time level. Adjacent values of
`i` also occupy consecutive memory locations in Fortran.

**Discuss before editing.** What could go wrong if the stencil wrote
its results back into `phi_old`? Trace the left neighbour read by the
second point. A SIMD directive is a promise about safe execution.
It cannot fix a dependence between successive iterations.

## Your task

Edit the two marked loops in the
[starter module](../source-code/exercise-27/skeleton/heat_equation.f90).
The [driver](../source-code/exercise-27/skeleton/main.f90) needs no changes.

1. In `advance_interior`, put `!$omp simd` immediately before the
   inner `do i` loop and `!$omp end simd` immediately after its
   `end do`. Keep the outer `!$omp do` on rows.
2. In `advance_checked`, do the same, adding
   `reduction(max:max_change)` to the opening SIMD directive.
   Keep the existing reduction on the outer loop too.
3. Leave vector width and handling of leftover points to the compiler.
   The arrays are contiguous, but their interior rows need not start
   on a vector alignment boundary.

### Why two reductions?

| Construct | What gets combined | Where the result goes |
|---|---|---|
| Inner `simd` | Changes from the lanes in this row | The thread's running maximum, including its earlier rows |
| Outer `do` | Maxima from all threads | The shared maximum for this time step |

Keep the reset in `single` after the outer loop. Resetting at the
start of every row would discard earlier maxima. The end of the SIMD
loop adds no team barrier. The outer loop's barrier still protects
the rate calculation.

## Build and check

From the repository root with Fortran OpenMP enabled, run

```sh
pixi run configure
pixi run build ex27 ex27_solution
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
pixi run python tests/check_cli.py "$PWD/build/debug/bin/ex27"
pixi run python tests/check_stopping.py ./build/debug/bin/ex27
pixi run test -R ex27
```

The Python checks exercise your fixed-step and checked paths. The
stopping check includes a single interior point and a rectangular
grid with 31 interior points per row. The latter should stop after
2,679 steps. CTest runs the supplied solution with 1, 2 and 4 threads.
The unchanged starter can pass these tests. Compare your directives
with the [solution](../source-code/exercise-27/solution/heat_equation.f90).

## Check what the compiler did

Use GNU Fortran's report to compare the original loops with your loops.
Compile the modules separately so you can inspect them without changing
the project's build flags.

```sh
mkdir -p build/simd
for src in exercise-26/solution exercise-27/skeleton; do
    echo "$src"
    pixi run gfortran -O3 -fopenmp -fopt-info-vec-optimized -Jbuild/simd \
        -c "source-code/$src/heat_equation.f90" -o build/simd/stencil.o
done
```

Substitute `exercise-27/solution` to check the supplied solution.
Match reported line numbers to both stencil procedures. Initialisation
and compiler-generated reduction loops can also appear in the report.
Try `-fopt-info-vec-all` for missed opportunities. A missed outer loop
can coexist with a vectorised inner loop.

## Benchmark

On Linux, choose one available logical CPU per physical core. Replace
the example IDs after checking the topology and affinity mask.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex26_solution ex27 ex27_solution
bench=source-code/exercise-27/benchmark.py
pixi run python "$bench" --cpus 0 2 4 6 8 10 12 14 --repeats 8
pixi run python "$bench" --cpus 0 2 4 6 8 10 12 14 --repeats 8 --fixed-steps
```

The [benchmark](../source-code/exercise-27/benchmark.py) compares your
`ex27` with `ex26_solution`. Add `--solution` to both runs for the
supplied solution. The first run uses a tolerance of `1e-12` to exercise
both reductions on every step. The second omits the stopping check.

Compare **Ex26 / Ex27** at equal thread counts. Start with one thread,
where SIMD is still active. Does the compiler already vectorise Exercise
26? Does the answer predict which version is faster? Compare your
observations with the [measured results](exercise-27-results.md).
Use the [compiler report guide](compiler-reports.md#compare-exercises-26-and-27)
to check the inner loops in both versions.

## Optional experiment — Does more work per thread help?

Predict what will happen to eight-thread efficiency when the two grids
grow beyond the shared cache. Repeat the first benchmark command with
`--large` to include 4097 × 4097 and 8193 × 8193 grids. The largest
case needs just over 1 GiB for the two arrays alone. Allow extra memory
for the runtime and other processes to avoid swapping.

Compare each program with its own one-thread run on the **same grid**.
Which size benefits most from increasing the thread count from four
to eight? See the [large-grid experiment](exercise-27-scaling.md).

## Optional experiment — Does thread pinning help?

Keep the number of threads and available CPUs fixed. Predict whether
letting Linux move threads between those CPUs will affect the time loop.
Run the [thread pinning comparison](exercise-27-pinning.md) and check
the affinity masks before interpreting the timings.

In [Exercise 28](exercise-28.md), measure the bandwidth available to
the stencil and use a Roofline model to interpret the scaling results.
