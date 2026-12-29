# Exercise 22 — Explicit OpenMP versus automatic parallelisation

**Explicit OpenMP achieved its best speedup of 2.86× with eight
threads on the 1025 × 1025 grid.** Both automatic builds reached 3.34×
there. On the smallest grid the lowest median was the four-thread
OpenMP run. These figures apply to the machine, compiler, placement
and workload tested. The timing ranges overlap, and other systems
can give different rankings.

## What changed?

The [OpenMP solution](../source-code/exercise-22/solution/heat_equation.f90)
uses one `parallel do` per step. Static scheduling gives each thread
a block of interior rows. The inner loop traverses the contiguous first
index. All four boundary assignments run serially.

The closest comparison is **Auto loops**. It uses the same explicit
loops as the serial build, with GCC's automatic parallelisation enabled.
**Auto concurrent** uses the two-index `do concurrent` from Exercise 12.
The compiler generated parallel paths for both the interior and boundary
loops in the automatic builds. Its runtime choices can depend on loop
length. The [earlier compiler inspection](do-concurrent-openmp.md)
describes the evidence.

## Time spent in the time loop

Each entry gives the median in milliseconds followed by the minimum
and maximum over eight measured rounds. All four builds were timed
together in this experiment. Compare within each column.

| Build | Threads | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---|---:|---:|---:|---:|
| Serial | 1 | 35.266 (31.692–44.376) | 92.301 (69.710–104.220) | 135.330 (111.151–159.075) |
| OpenMP | 1 | 44.162 (39.798–51.229) | 93.929 (81.209–100.347) | 133.748 (120.189–165.346) |
| Auto loops | 1 | 46.422 (38.377–77.399) | 94.936 (82.372–119.844) | 143.019 (118.269–167.439) |
| Auto concurrent | 1 | 41.673 (36.242–74.015) | 92.965 (80.440–139.427) | 143.078 (124.948–184.009) |
| OpenMP | 2 | 29.507 (21.753–42.032) | 53.524 (48.995–64.903) | 106.395 (97.158–130.755) |
| Auto loops | 2 | 26.876 (23.948–37.955) | 59.349 (45.963–75.225) | 103.915 (97.389–130.289) |
| Auto concurrent | 2 | 29.012 (21.322–71.189) | 57.192 (49.386–71.359) | 105.213 (97.190–121.584) |
| OpenMP | 4 | 23.697 (22.097–36.325) | 41.050 (37.472–45.562) | 98.512 (83.537–111.941) |
| Auto loops | 4 | 24.973 (17.548–33.107) | 42.889 (35.342–56.171) | 102.093 (77.307–111.709) |
| Auto concurrent | 4 | 24.207 (18.635–38.153) | 41.709 (31.372–48.585) | 95.035 (84.544–126.072) |
| OpenMP | 8 | 40.383 (19.974–135.977) | 32.272 (28.194–45.094) | 108.634 (90.412–120.288) |
| Auto loops | 8 | 30.113 (21.610–301.883) | 27.659 (24.851–71.861) | 96.728 (77.143–138.843) |
| Auto concurrent | 8 | 42.929 (22.121–94.257) | 27.657 (23.819–32.534) | 97.602 (89.629–113.079) |

## OpenMP speedup and efficiency

The baseline is the serial nested-loop executable on one CPU.
Each entry shows the serial median divided by the explicit OpenMP
median. The percentage is that speedup divided by the thread count.

| Threads | 257 × 257 | 1025 × 1025 | 2049 × 1537 |
|---:|---:|---:|---:|
| 1 | 0.80× (79.9%) | 0.98× (98.3%) | 1.01× (101.2%) |
| 2 | 1.20× (59.8%) | 1.72× (86.2%) | 1.27× (63.6%) |
| 4 | 1.49× (37.2%) | 2.25× (56.2%) | 1.37× (34.3%) |
| 8 | 0.87× (10.9%) | 2.86× (35.8%) | 1.25× (15.6%) |

The one-thread OpenMP executable differs from the serial executable.
It still enters parallel regions. A measured one-thread efficiency
slightly above 100% is plausible with different code generation and
run-to-run variation.

## Did keeping the boundaries serial help?

* **257 × 257.** Four OpenMP threads took 23.697 ms, compared with
  24.973 ms for Auto loops. The ranges overlap. At eight threads the
  OpenMP median exceeded the serial time. Some individual runs were
  unusually slow, including a 302 ms Auto loops run.
* **1025 × 1025.** Moving from four to eight OpenMP threads reduced
  elapsed time from 41.050 to 32.272 ms while efficiency fell from
  56.2% to 35.8%. Both automatic builds finished in about 27.66 ms
  at eight threads.
* **2049 × 1537.** Four OpenMP threads gave a 1.37× speedup. Eight
  gave only 1.25×. More cores did not deliver proportional throughput.

The results give no consistent advantage to explicit work sharing.
The experiment compares complete implementations. It cannot isolate
the cost of boundary work from other code generation and scheduling
differences. Synchronisation overhead on short loops and memory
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
pixi run python source-code/exercise-22/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8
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
