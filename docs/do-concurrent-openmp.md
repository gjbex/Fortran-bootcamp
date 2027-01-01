# From `do concurrent` to OpenMP

**Can the compiler run the same subroutine on multiple cores by changing
only the build flags?** Yes. GNU Fortran 16.2 achieved a 4.65× speedup
with eight threads on the 1025 × 1025 grid. Four threads gave the lowest
median for `do concurrent` on the smallest and largest grids.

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

All three executables use the [Exercise 21 driver](../source-code/exercise-21/solution/main.f90).
Each update calls `advance(phi_old, phi, rx, ry)` with caller-allocated
arrays. The [concurrent subroutine](../source-code/exercise-12/concurrent_subroutine.f90)
uses the two-index loop from Exercise 12. The original function is still
available for the [Exercise 12 syntax comparison](exercise-12-results.md).
Only the two automatic builds enable the extra optimisation on the
numerical module.

| Executable | Spatial loop | Numerical module options |
|---|---|---|
| `ex12_concurrent_serial` | `do concurrent` | `-O3` |
| `ex12_auto` | Same source | `-O3 -ftree-parallelize-loops` |
| `ex12_auto_loops` | Ordinary nested `do` loops from Exercise 21 | `-O3 -ftree-parallelize-loops` |

We checked three kinds of evidence.

1. **Compiler output.** With `-fopt-info-loop-optimized`, GNU Fortran
   reported parallelising the outer stencil loop in both automatic
   builds. It also reported vectorisation and generated parallel paths
   for the two strided boundary assignments at lines 39 and 40.
2. **Runtime teams.** With `OMP_DISPLAY_AFFINITY=TRUE` the runtime
   reported teams of 2, 4 and 8 threads on distinct logical CPUs in
   the corresponding verification runs.
3. **Worker activity.** In separate 4,000-step runs on a 1025 × 1025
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
| Serial | 19.777 (18.853–21.556) | 59.571 (48.487–93.713) | 113.956 (97.897–222.142) |
| Auto, 1 | 22.497 (20.528–33.148) | 66.798 (56.943–99.138) | 122.955 (99.449–253.417) |
| Auto, 2 | 12.096 (11.031–18.970) | 33.534 (26.181–51.816) | 109.988 (82.000–137.505) |
| Auto, 4 | 7.720 (6.652–10.106) | 15.717 (12.631–35.271) | 90.005 (76.599–121.156) |
| Auto, 8 | 8.001 (7.298–11.034) | 12.808 (9.389–26.087) | 103.878 (81.660–132.318) |
| Ordinary loops, auto, 8 | 7.881 (7.291–11.282) | 13.098 (12.065–43.780) | 85.798 (76.916–116.457) |

The respective time steps were `1e-6`, `1e-7` and `5e-8`.
The [144 individual timings](do-concurrent-openmp.csv) are in seconds.

### Speedup and efficiency

Divide the ordinary serial `do concurrent` median by the automatically
threaded median to get speedup. Divide that speedup by the number of
threads to get efficiency. The one-thread automatic build is a separate
control because the compiler can generate different code even when
only one thread runs.

| Threads for automatic `do concurrent` | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---:|---:|---:|---:|
| 2 | 1.63× (81.7%) | 1.78× (88.8%) | 1.04× (51.8%) |
| 4 | 2.56× (64.0%) | 3.79× (94.8%) | 1.27× (31.7%) |
| 8 | 2.47× (30.9%) | 4.65× (58.1%) | 1.10× (13.7%) |

The middle grid took 15.717 ms with four threads and 12.808 ms with eight.
On the other two grids the eight-thread median was higher. Small loops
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
pixi run cmake --build --preset release --target ex12_concurrent_serial ex12_auto ex12_auto_loops
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-12/benchmark_auto.py --cpus 0 2 4 6 8 10 12 14 --repeats 8 \
    --csv build/do-concurrent-openmp.csv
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
