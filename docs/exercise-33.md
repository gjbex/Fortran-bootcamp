# Exercise 33 — Where must the team wait?

**20 minutes of teaching and 20 minutes of practice.** Compute two
independent material properties from a saved temperature field, then
use both to compute a third. Remove one unnecessary wait while
protecting the data needed by the last loop.

## Trace the dependencies

Read the [material model](heat-equation.md#two-independent-material-properties).
For each nonnegative dimensionless temperature $u$, the relative
conductivity $K$, relative volumetric heat capacity $H$ and relative
diffusivity $A$ are

$$
K = 1 + 0.2u, \qquad H = 1 + 0.1u, \qquad A = K/H.
$$

All ratios are relative to the cold material. At a point with $u=1$,
expect 1.2, 1.1 and approximately 1.090909 respectively. What values
should appear at the edges?

```text
                  ┌── conductivity ──┐
temperature ─────┤                  ├── diffusivity
                  └── capacity ──────┘
```

The first two loops both read the temperature. They write different
arrays and neither reads the other's output. A thread that finishes
its conductivity rows can immediately start its capacity rows.
The division needs both results.

## Follow one row

The first two loops use `schedule(static)`. The division deliberately
uses `schedule(static,1)` to change row ownership. Consider eight rows
and two threads with the following assignment.

| Thread | Conductivity and capacity | Diffusivity |
|---|---|---|
| 0 | 1, 2, 3, 4 | 1, 3, 5, 7 |
| 1 | 5, 6, 7, 8 | 2, 4, 6, 8 |

Imagine thread 0 reaches row 5 of the division while thread 1 is still
computing capacity. Which value could be missing? Why would the barrier
at the end of the division come too late?

## Your task

Edit `independent_loops` in [skeleton/main.f90](../source-code/exercise-33/skeleton/main.f90).
The starter already computes correct fields. The two versions initially
have identical synchronisation. Leave `baseline_loops` unchanged.

1. Replace both closing directives of the independent loops with
   `!$omp end do nowait`. In Fortran, `nowait` goes on the closing
   directive. It lets each thread continue after its own assigned work.
   Every thread still encounters the same loops in the same order.
2. Before returning from `independent_loops`, insert one
   `!$omp barrier` after the second `end do nowait`. All threads in
   the team must reach it. This ensures both arrays are ready and
   visible before any thread starts the division. A procedure return
   by itself provides no such synchronisation.
3. Keep the implicit barrier at the end of the division in `measure`.
   In a repeated measurement, a fast thread could otherwise overwrite
   a property while another thread was still reading it.

Make the first two changes together. Removing both waits without
adding the barrier introduces a race. Never put the barrier inside
`single` or a condition reached by only some threads.

| End of stage | Baseline | Completed exercise |
|---|---|---|
| Conductivity | Implicit barrier | Continue immediately |
| Capacity | Implicit barrier | Explicit barrier after the loop |
| Diffusivity | Implicit barrier | Implicit barrier |

**Could you use fewer directives?** Yes. Putting `nowait` on the first
loop alone and keeping the second implicit barrier gives the same
synchronisation here. The explicit version makes the point where both
results are needed visible. Adding an explicit barrier while retaining
the second implicit barrier would make the team wait twice.

## Build and check

From the repository root with Fortran OpenMP enabled, run

```sh
pixi run configure
pixi run build ex33 ex33_solution
mkdir -p build/ex33
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false
./build/debug/bin/ex33 source-code/exercise-13/example.txt -o build/ex33/sample
cat build/ex33/sample-diffusivity.txt
pixi run python source-code/exercise-33/benchmark.py --check ./build/debug/bin/ex33
pixi run test -R ex33
```

The program runs both methods and checks all three fields against
serial expressions after each timed batch. The optional prefix saves
the final `nowait` fields with suffixes `-conductivity.txt`,
`-capacity.txt` and `-diffusivity.txt`. All three retain the input
snapshot's grid and time metadata. Each cold edge should contain ones.

The Python check compares the files with NumPy for one and seven
passes using 1, 2 and 4 threads. CTest exercises the
[solution](../source-code/exercise-33/solution/main.f90).
Passing these checks cannot prove the absence of a race. Repeated
passes even use identical inputs, so reading a previous pass's values
could give the expected answer. Explain the row 5 example before
considering the exercise complete.

## Benchmark

On Linux with `taskset`, choose one available logical CPU per physical
core. Replace the example CPU IDs after inspecting the first two commands.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex33 ex33_solution
pixi run python source-code/exercise-33/benchmark.py --cpus 0 2 4 6 8 10 12 14
```

The [benchmark](../source-code/exercise-33/benchmark.py) uses your
`ex33` by default. Add `--solution` for the supplied version. Predict
which grid will benefit most from saving one barrier per pass. Compare
the ratio of median times with the number of rounds won by `nowait`.
Does the fastest method at eight threads also beat one thread?

See the [measured results](exercise-33-results.md). As an extension,
consider fusing all three computations in one loop. Which dependencies
would then be satisfied within a single iteration?

In [Exercise 34](exercise-34.md), use tasks to process independent
tiles and decide when the thread creating them must wait.
