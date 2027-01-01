# From `do concurrent` to OpenMP

**Can the Exercise 12 stencil use multiple cores without changing the
Fortran source?** Yes. On the tested machine GNU Fortran 16.2 generated
threaded code when we enabled automatic loop parallelisation. Four
threads gave the lowest median time on each grid, with a peak speedup
of 2.30×. On the smallest grid eight threads took almost twice as long
as the ordinary serial build.

These results describe one compiler, machine and workload. The best
thread count can change with the grid, compiler, host load and thread
placement.

## What does the language promise?

[Exercise 12](exercise-12.md) expresses the spatial update with
`do concurrent`. The iterations must work in any permitted order.
Here each one reads the old field and writes a distinct element of the
new field. A compiler can use a serial loop, SIMD instructions, multiple
threads or a combination. Fortran does not prescribe a team size.
[LLVM Flang's discussion](https://flang.llvm.org/docs/DoConcurrent.html)
explains why this construct alone cannot guarantee parallel execution.

Compiler options differ.

* [GNU Fortran via GCC 16](https://gcc.gnu.org/onlinedocs/gcc-16.1.0/gcc/Optimize-Options.html#index-ftree-parallelize-loops)
  provides `-ftree-parallelize-loops`. The flag without a count lets
  the OpenMP runtime use `OMP_NUM_THREADS`. Appending `=4` requests
  four threads at compile time. This optimisation can also apply to
  ordinary loops.
* [NVIDIA Fortran](https://docs.nvidia.com/hpc-sdk/compilers/hpc-compilers-user-guide/index.html#stdpar-fortran)
  provides `-stdpar=multicore` for CPU threads and `-stdpar=gpu` for
  GPU execution of eligible `do concurrent` loops. We tested GNU Fortran
  only.

## Was the stencil actually threaded?

Follow [Checking SIMD and threading](compiler-reports.md) to reproduce
the compiler and runtime checks and compare GNU and Intel Fortran.

We built three executables with the same double-precision driver.
Only the two automatic builds enable the extra optimisation on the
numerical module.

| Executable | Spatial loop | Numerical module options |
|---|---|---|
| `ex12_solution` | `do concurrent` | `-O3` |
| `ex12_auto` | Same source | `-O3 -ftree-parallelize-loops` |
| `ex12_auto_loops` | Ordinary nested `do` loops from Exercise 6 | `-O3 -ftree-parallelize-loops` |

We checked three kinds of evidence.

1. **Compiler output.** With `-fopt-info-loop-optimized`, GNU Fortran
   reported parallelising the outer stencil loop in both automatic
   builds. It also reported vectorisation and generated parallel paths
   for the four boundary assignments. Compiling the unchanged Exercise 12
   module with `-O3 -fopenmp` alone produced no OpenMP runtime references
   for this kernel.
2. **Runtime teams.** With `OMP_DISPLAY_AFFINITY=TRUE` the runtime
   reported teams of 2, 4 and 8 threads on distinct logical CPUs in
   the corresponding verification runs.
3. **Worker activity.** In separate 1,000-step runs on a 1025 × 1025
   grid, we sampled Linux per-thread CPU time from
   `/proc/PID/task/TID/schedstat` over about 0.25 seconds. The serial
   build had one active thread. Both four-thread builds had four active
   threads, each accumulating about a quarter second of CPU time.
   This check includes runtime overhead and waiting that consumes CPU.

## Time spent in the time loop

Times are medians in milliseconds over eight measured rounds. Parentheses
give the observed minimum and maximum. The timer includes the stencil,
cold boundaries and buffer swaps. It excludes initialisation, file I/O
and the final maximum. The three grids use different step counts, so
compare implementations within a column.

| Build and requested threads | 257 × 257, 500 steps | 1025 × 1025, 60 steps | 2049 × 1537, 24 steps |
|---|---:|---:|---:|
| Serial | 45.281 (38.382–74.935) | 99.043 (86.580–114.843) | 158.961 (129.096–201.381) |
| Auto, 1 | 59.181 (32.755–116.786) | 105.151 (94.644–131.263) | 151.208 (135.572–185.052) |
| Auto, 2 | 42.093 (23.407–71.345) | 67.033 (54.025–106.439) | 127.951 (101.620–151.825) |
| Auto, 4 | 30.464 (20.921–85.517) | 42.995 (34.476–56.882) | 105.103 (93.079–165.894) |
| Auto, 8 | 85.295 (21.491–149.930) | 44.804 (28.573–85.383) | 112.489 (89.080–189.065) |
| Ordinary loops, auto, 8 | 48.481 (33.451–2010.557) | 36.978 (30.599–43.202) | 156.937 (108.081–261.367) |

The respective time steps were `1e-6`, `1e-7` and `5e-8`. The unusually
long 2,011 ms ordinary-loop run on the smallest grid is included.
Its cause is unknown. Several timing ranges overlap substantially.

### Speedup and efficiency

Divide the ordinary serial `do concurrent` median by the automatically
threaded median to get speedup. Divide that speedup by the number of
threads to get efficiency. The one-thread automatic build is a separate
control because the compiler can generate different code even when
only one thread runs.

| Threads for automatic `do concurrent` | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---:|---:|---:|---:|
| 2 | 1.08× (54%) | 1.48× (74%) | 1.24× (62%) |
| 4 | 1.49× (37%) | 2.30× (58%) | 1.51× (38%) |
| 8 | 0.53× (7%) | 2.21× (28%) | 1.41× (18%) |

The middle grid took 43.0 ms with four threads and 44.8 ms with eight.
There is little evidence that the extra four cores helped. Small loops
can spend much of their time starting and synchronising parallel work.
Larger grids can be limited by memory bandwidth. These are possible
explanations. We did not measure bandwidth or synchronisation costs.

## Repeat the experiment

We used the Pixi GNU Fortran 16.2 release build under WSL2 on an Intel
Core i7-11800H with eight cores and two hardware threads per core as
reported by Linux. The optional targets require GNU Fortran 16 or newer.
The [benchmark](../source-code/exercise-12/benchmark_auto.py) uses Linux
`taskset`. Run from the repository root.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex12_solution ex12_auto ex12_auto_loops
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-12/benchmark_auto.py --cpus 0 2 4 6 8 10 12 14 --repeats 8
```

Replace the example list with one available logical CPU per physical
core. Each run uses the first requested number of IDs. The script sets
`OMP_DYNAMIC=FALSE`, `OMP_PLACES=threads` and `OMP_PROC_BIND=close`.
It verifies the full field against Python after seven steps on a
513 × 385 grid, then discards one warm-up per configuration and grid.
It shuffles the order each round with a fixed seed and compares the
final maxima. All checks passed on this system.

## The first OpenMP question

The ordinary loops also ran on multiple threads. What would we like
to control ourselves? Start with the outer spatial loop in the
[Exercise 21 subroutine](../source-code/exercise-21/solution/heat_equation.f90).
Give each thread a block of rows, keep the first index varying fastest
and finish the entire new field before swapping buffers. Leave the time
loop sequential because the next step needs the preceding result.

Predict whether explicitly sharing just the interior loop and leaving
the short boundary assignments serial will help on the smallest grid.
This gives a concrete hypothesis to test with an OpenMP
`parallel do` and `schedule(static)`.

Test that prediction in [Exercise 22](exercise-22.md).

For the design decision after adding a stopping criterion, see
[Is do concurrent enough for the heat equation?](do-concurrent-or-openmp.md).
