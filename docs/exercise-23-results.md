# Exercise 23 — Persistent versus per-step OpenMP regions

**Keeping one team for the whole time loop helped most on the largest
grid with four threads.** The median fell from 88.469 to 76.756 ms,
a 13.2% reduction. The persistent version won seven of eight paired
rounds there. On the two smaller grids with four threads, Exercise 22
was faster. These measurements apply to the tested machine, compiler,
runtime and workload. Other systems and runs can give different rankings.

## Equal-thread comparison

Each entry gives the median time in milliseconds followed by the
observed minimum and maximum. The ratio divides the Exercise 22 median
by the Exercise 23 median. Values above one favour Exercise 23. The last
column counts rounds in which the persistent version took less time.

| Grid | Threads | Ex22 per step (ms) | Ex23 persistent (ms) | Ex22 / Ex23 | Ex23 wins |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 1 | 36.900 (29.736–57.779) | 35.233 (30.479–51.419) | 1.047 | 3/8 |
| 257 × 257 | 2 | 20.972 (17.454–39.260) | 29.396 (18.768–35.380) | 0.713 | 4/8 |
| 257 × 257 | 4 | 16.893 (13.439–31.051) | 22.666 (15.512–46.164) | 0.745 | 1/8 |
| 257 × 257 | 8 | 27.008 (14.182–267.128) | 26.521 (12.749–40.211) | 1.018 | 4/8 |
| 1025 × 1025 | 1 | 77.422 (61.994–109.730) | 81.766 (67.407–98.606) | 0.947 | 5/8 |
| 1025 × 1025 | 2 | 48.917 (39.532–54.249) | 49.289 (45.007–54.512) | 0.992 | 4/8 |
| 1025 × 1025 | 4 | 28.351 (23.885–41.347) | 37.997 (25.347–42.635) | 0.746 | 2/8 |
| 1025 × 1025 | 8 | 26.096 (22.835–54.811) | 28.540 (24.838–74.349) | 0.914 | 3/8 |
| 2049 × 1537 | 1 | 117.283 (107.380–142.642) | 122.098 (104.112–153.466) | 0.961 | 4/8 |
| 2049 × 1537 | 2 | 88.027 (76.600–107.613) | 88.585 (78.258–95.619) | 0.994 | 3/8 |
| 2049 × 1537 | 4 | 88.469 (74.428–97.868) | 76.756 (71.853–98.334) | 1.153 | 7/8 |
| 2049 × 1537 | 8 | 83.558 (74.829–104.073) | 88.892 (72.146–132.671) | 0.940 | 2/8 |

The smallest grid had a particularly slow 267 ms Exercise 22 run
with eight threads. Both implementations won four rounds in that
configuration. The 1.8% difference in medians is weak evidence for
a performance advantage.

## Best measured time on each grid

The serial baseline is the ordinary nested-loop solver. Speedups use
its median divided by the best median for each OpenMP build. Both
OpenMP versions and the baseline were measured in the same experiment.

| Grid | Serial (ms) | Ex22 threads | Ex22 speedup | Ex23 threads | Ex23 speedup |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 34.352 | 4 | 2.03× | 4 | 1.52× |
| 1025 × 1025 | 70.410 | 8 | 2.70× | 8 | 2.47× |
| 2049 × 1537 | 129.882 | 8 | 1.55× | 4 | 1.69× |

## Why can a persistent region be slower?

Exercise 22 enters a parallel region on each update, but the runtime
can retain workers between regions. Exercise 23 removes repeated region
entry and exit. It still synchronises after the row updates and again
after one thread has finished the edges and exchanged the arrays.
Other threads wait while the selected thread does that work.

The experiment compares two complete time loops. Exercise 23 also
changes the array-valued function into a subroutine operating on
shared buffers and moves boundary assignments to the end of the step.
The measurements cannot separate these effects from scheduling,
memory traffic or synchronisation costs. In particular, they do not
measure the cost of creating an operating-system thread.

## Repeat the experiment

We used GNU Fortran 16.2 with `-O3` and OpenMP under WSL2 on an Intel
Core i7-11800H. Linux reported eight cores and two hardware threads
per core. We chose one logical CPU per core. The first requested
number of IDs was used for each run with `OMP_DYNAMIC=FALSE`,
`OMP_PLACES=threads` and `OMP_PROC_BIND=close`.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex12_baseline ex22_solution ex23_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-23/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8
```

Choose CPU IDs available on your machine. The
[shared benchmark driver](../source-code/exercise-12/benchmark_auto.py)
checked all nine configurations against Python on a 513 × 385 grid
after seven updates. All fields passed. The GNU runtime reported
distinct bindings for each requested team of 2, 4 and 8 threads.

| Grid | Time step | Updates |
|---|---:|---:|
| 257 × 257 | 1e-6 | 500 |
| 1025 × 1025 | 1e-7 | 60 |
| 2049 × 1537 | 5e-8 | 24 |

Each configuration received one discarded warm-up per grid and eight
measured runs. Execution order was shuffled each round with a fixed
seed. The timer covered parallel region entry and exit, stencil updates,
boundary assignments and swaps. It excluded grid allocation,
initialisation, the final maximum and file I/O. Final maxima agreed
within tolerance in every timed round.

Return to [Exercise 23](exercise-23.md).
