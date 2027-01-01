# Exercise 22 — Explicit OpenMP versus automatic parallelisation

**Explicit OpenMP reached 4.39× speedup on the 1025 × 1025 grid with
eight threads.** Automatic parallelisation of ordinary loops reached
4.94× and `do concurrent` reached 5.14× there. At four threads on the
same grid, explicit OpenMP had the lowest median of the three.

> These results apply to the tested machine, compiler, thread placement
> and workload. Timing ranges overlap. Repeat the measurements locally
> before choosing an implementation or thread count.

## What changed?

The [OpenMP solution](../source-code/exercise-22/solution/heat_equation.f90)
uses the [Exercise 21 subroutine](exercise-21.md) with one `parallel do`
per step. The caller supplies both arrays. Static scheduling gives each thread
a block of interior rows. The inner loop traverses the contiguous first
index. All four boundary assignments run serially.

The serial baseline and both automatic builds use array-valued functions.
**Auto loops** uses the serial build's explicit loops with GCC's automatic
parallelisation enabled.
**Auto concurrent** uses the two-index `do concurrent` from Exercise 12.
The compiler generated parallel paths for both the interior and boundary
loops in the automatic builds. Its runtime choices can depend on loop
length. The [earlier compiler inspection](do-concurrent-openmp.md)
describes the evidence.

## Time spent in the time loop

Each entry gives the median in milliseconds followed by the minimum
and maximum over eight measured rounds. All four builds were timed
together in this experiment. Compare within each column.
The [312 individual timings](exercise-22-results.csv) are in seconds.

| Build | Threads | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---|---:|---:|---:|---:|
| Serial | 1 | 19.867 (18.620–28.488) | 64.568 (50.050–95.542) | 91.985 (87.626–129.286) |
| OpenMP | 1 | 22.692 (21.113–26.725) | 70.891 (52.427–99.810) | 114.684 (87.980–152.623) |
| Auto loops | 1 | 22.190 (20.965–25.155) | 70.542 (53.020–101.403) | 107.000 (100.222–139.378) |
| Auto concurrent | 1 | 22.414 (20.660–24.060) | 73.780 (57.190–102.716) | 109.760 (89.369–135.786) |
| OpenMP | 2 | 12.115 (11.165–13.417) | 31.449 (26.138–53.491) | 93.669 (79.030–126.218) |
| Auto loops | 2 | 12.296 (10.806–14.135) | 37.057 (28.531–80.879) | 86.564 (74.709–101.960) |
| Auto concurrent | 2 | 12.094 (11.048–13.368) | 33.674 (26.264–42.979) | 93.086 (76.565–123.025) |
| OpenMP | 4 | 7.688 (6.663–12.152) | 16.170 (13.113–24.954) | 80.770 (73.252–84.777) |
| Auto loops | 4 | 7.966 (6.061–10.776) | 17.585 (13.325–29.189) | 85.618 (73.470–92.058) |
| Auto concurrent | 4 | 7.021 (6.228–23.976) | 17.562 (12.400–28.181) | 82.091 (69.214–121.950) |
| OpenMP | 8 | 7.612 (7.060–10.437) | 14.705 (9.892–17.537) | 87.485 (80.780–109.399) |
| Auto loops | 8 | 8.062 (7.430–9.278) | 13.080 (11.582–16.102) | 80.477 (72.062–111.573) |
| Auto concurrent | 8 | 7.611 (7.284–8.325) | 12.553 (11.846–16.408) | 83.141 (76.051–101.867) |

## OpenMP speedup and efficiency

The baseline is the serial nested-loop executable on one CPU.
Each entry shows the serial median divided by the explicit OpenMP
median. The percentage is that speedup divided by the thread count.

| Threads | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---:|---:|---:|---:|
| 1 | 0.88× (87.6%) | 0.91× (91.1%) | 0.80× (80.2%) |
| 2 | 1.64× (82.0%) | 2.05× (102.7%) | 0.98× (49.1%) |
| 4 | 2.58× (64.6%) | 3.99× (99.8%) | 1.14× (28.5%) |
| 8 | 2.61× (32.6%) | 4.39× (54.9%) | 1.05× (13.1%) |

On the middle grid the two-thread efficiency slightly exceeds 100%.
The baseline and the OpenMP executable use different procedure interfaces,
and the serial times varied from 50 to 96 ms. A measured speedup of
2.05× alone gives little evidence of superlinear scaling.

## Did keeping the boundaries serial help?

* **257 × 257.** Doubling the OpenMP team from four to eight threads
  saved less than 0.1 ms. The lowest median was 7.021 ms for automatic
  `do concurrent` with four threads.
* **1025 × 1025.** Moving from four to eight OpenMP threads reduced
  the median from 16.170 to 14.705 ms while efficiency fell from
  99.8% to 54.9%. Automatic `do concurrent` took 12.553 ms at eight threads.
* **2049 × 1537.** Four OpenMP threads gave a 1.14× speedup. Eight
  gave only 1.05×. The best median for each parallel build was between
  80 and 83 ms.

The results give no consistent advantage to explicit work sharing.
The experiment compares complete implementations. It cannot isolate
the cost of boundary work from the choice of function or subroutine,
code generation and scheduling. Synchronisation overhead on short loops and memory
bandwidth on large grids are plausible explanations to investigate.

## Repeat the experiment

We used GNU Fortran 16.2 with `-O3` under WSL2 on an Intel Core
i7-11800H. Linux reported eight cores with two hardware threads each.
We selected one logical CPU per core. The automatic builds used
`-ftree-parallelize-loops` on their numerical modules. CMake supplied
`-fopenmp` for the explicit build.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex12_baseline ex12_auto_loops ex12_auto ex22_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-22/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8 \
    --csv build/exercise-22.csv
```

Choose CPU IDs available on your machine. The script uses the first
requested number of IDs with `OMP_PLACES=threads`, `OMP_PROC_BIND=close`
and `OMP_DYNAMIC=FALSE`. During the numerical checks the GNU runtime
reported distinct CPU bindings for each requested team of 2, 4 and 8.
All 13 configurations passed the full-field Python comparison on a
513 × 385 grid after seven updates.

| Grid | Time step | Updates |
|---|---:|---:|
| 257 × 257 | 1e-6 | 500 |
| 1025 × 1025 | 1e-7 | 60 |
| 2049 × 1537 | 5e-8 | 24 |

The [benchmark](../source-code/exercise-22/benchmark.py) discarded one
warm-up per grid and configuration and shuffled execution order with
a fixed seed. The timer covered boundary assignments, stencil updates
and buffer swaps. It excluded grid allocation, initialisation, file I/O
and the final maximum. All final maxima agreed within tolerance.
Parallel initialisation can start the automatic builds' workers before
the timer starts. The explicit build enters its first parallel region
inside the timer. Separate processes are used for each measurement.

Return to [Exercise 22](exercise-22.md).
