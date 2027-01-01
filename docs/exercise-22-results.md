# Exercise 22 — Explicit OpenMP versus automatic parallelisation

**All three parallel builds reached their highest speedup on the
1025 × 1025 grid with eight threads.** Automatic parallelisation of
ordinary loops reached 4.83×, automatic `do concurrent` reached 4.69×
and explicit OpenMP reached 4.48×. Less than a millisecond separated
the three medians.

> These results apply to the tested machine, compiler, thread placement
> and workload. Timing ranges overlap. Repeat the measurements locally
> before choosing an implementation or thread count.

## What changed?

The [OpenMP solution](../source-code/exercise-22/solution/heat_equation.f90)
uses the [Exercise 21 subroutine](exercise-21.md) with one `parallel do`
per step. The caller supplies both arrays. Static scheduling gives each thread
a block of interior rows. The inner loop traverses the contiguous first
index. All four boundary assignments run serially.

All four builds use the same call, `advance(phi_old, phi, rx, ry)`,
and the same allocation swap. **Serial** is `ex21_solution`.
**Auto loops** uses exactly that source with automatic parallelisation
enabled on the numerical module. **Auto concurrent** replaces the
nested loops with a [two-index concurrent loop](../source-code/exercise-12/concurrent_subroutine.f90).
In both automatic builds the [compiler report](do-concurrent-openmp.md)
shows threaded paths for the stencil and two strided boundary assignments.
The separate automatic experiment uses a serial concurrent baseline,
so compare speedups within each experiment.

## Time spent in the time loop

Each entry gives the median in milliseconds followed by the minimum
and maximum over eight measured rounds. All four builds were timed
together in this experiment. Compare within each column.
The [312 individual timings](exercise-22-results.csv) are in seconds.

| Build | Threads | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---|---:|---:|---:|---:|
| Serial | 1 | 20.340 (19.180–29.589) | 58.109 (55.992–108.809) | 94.534 (74.763–264.338) |
| OpenMP | 1 | 23.611 (21.742–35.922) | 70.817 (62.248–173.175) | 87.387 (79.144–143.162) |
| Auto loops | 1 | 25.855 (22.699–32.649) | 63.714 (57.931–203.456) | 86.280 (79.156–112.317) |
| Auto concurrent | 1 | 22.269 (21.465–31.590) | 63.639 (55.636–131.782) | 93.696 (84.453–108.726) |
| OpenMP | 2 | 13.006 (11.168–21.642) | 32.014 (28.639–42.181) | 75.758 (65.860–234.128) |
| Auto loops | 2 | 13.830 (11.560–19.837) | 36.117 (28.170–47.576) | 74.312 (63.647–224.564) |
| Auto concurrent | 2 | 12.359 (11.326–21.655) | 35.806 (27.508–48.175) | 83.761 (63.081–115.318) |
| OpenMP | 4 | 8.457 (6.831–15.772) | 18.557 (14.642–23.257) | 72.956 (58.031–83.538) |
| Auto loops | 4 | 9.223 (6.522–12.946) | 15.728 (13.060–45.396) | 67.440 (56.723–95.174) |
| Auto concurrent | 4 | 8.523 (6.515–12.308) | 17.108 (13.473–66.007) | 78.135 (61.624–104.602) |
| OpenMP | 8 | 8.460 (7.693–16.455) | 12.981 (12.230–17.008) | 81.048 (62.123–126.794) |
| Auto loops | 8 | 8.543 (7.632–13.856) | 12.026 (9.803–16.323) | 77.893 (62.838–169.574) |
| Auto concurrent | 8 | 8.750 (7.402–20.201) | 12.380 (12.044–15.165) | 83.045 (63.368–194.790) |

## OpenMP speedup and efficiency

The baseline is the serial nested-loop executable on one CPU.
Each entry shows the serial median divided by the explicit OpenMP
median. The percentage is that speedup divided by the thread count.

| Threads | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---:|---:|---:|---:|
| 1 | 0.86× (86.1%) | 0.82× (82.1%) | 1.08× (108.2%) |
| 2 | 1.56× (78.2%) | 1.82× (90.8%) | 1.25× (62.4%) |
| 4 | 2.41× (60.1%) | 3.13× (78.3%) | 1.30× (32.4%) |
| 8 | 2.40× (30.1%) | 4.48× (56.0%) | 1.17× (14.6%) |

The one-thread OpenMP median on the largest grid was lower than the
serial median. The serial runs ranged from 75 to 264 ms. Different
code generation and timing variation can both affect this ratio.

## Did keeping the boundaries serial help?

* **257 × 257.** The OpenMP medians at four and eight threads differed
  by only 0.003 ms. All three builds took about 8.5–8.8 ms at eight threads.
* **1025 × 1025.** Moving from four to eight OpenMP threads reduced
  the median from 18.557 to 12.981 ms while efficiency fell from
  78.3% to 56.0%. Automatic ordinary loops took 12.026 ms at eight threads.
* **2049 × 1537.** All three builds had their lowest median at four
  threads. Automatic ordinary loops took 67.440 ms, explicit OpenMP
  72.956 ms and automatic `do concurrent` 78.135 ms.

The results give no consistent advantage to explicit work sharing.
The experiment compares complete implementations. It cannot isolate
the cost of boundary work from code generation and scheduling.
Synchronisation overhead on short loops and memory
bandwidth on large grids are plausible explanations to investigate.

## Repeat the experiment

We used GNU Fortran 16.2 with `-O3` under WSL2 on an Intel Core
i7-11800H. Linux reported eight cores with two hardware threads each.
We selected one logical CPU per core. The automatic builds used
`-ftree-parallelize-loops` on their numerical modules. CMake supplied
`-fopenmp` for the explicit build.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_solution ex12_auto_loops ex12_auto ex22_solution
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
