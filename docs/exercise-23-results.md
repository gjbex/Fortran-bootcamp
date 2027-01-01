# Exercise 23 — Persistent versus per-step OpenMP regions

**Keeping one team for the whole time loop helped most on the
1025 × 1025 grid with four threads.** The median fell from 15.680 to
13.237 ms, a 15.6% reduction. The persistent version was faster in
five of eight rounds there. At eight threads on the same grid the
per-step version won six of eight rounds.

> These measurements apply to the tested machine, compiler, runtime,
> placement and workload. All paired configurations had overlapping
> timing ranges. Other systems and runs can give different rankings.

## Equal-thread comparison

Each entry gives the median time in milliseconds followed by the
observed minimum and maximum. The ratio divides the Exercise 22 median
by the Exercise 23 median. Values above one favour Exercise 23. The last
column counts rounds in which the persistent version took less time.
We timed Exercise 22 again alongside Exercise 23. Use these
[216 individual timings](exercise-23-results.csv), in seconds, for the
comparison. The [automatic parallelisation experiment](exercise-22-results.md)
ran separately.

| Grid | Threads | Ex22 per step (ms) | Ex23 persistent (ms) | Ex22 / Ex23 | Ex23 wins |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 1 | 21.200 (20.033–27.271) | 21.908 (21.130–24.411) | 0.968 | 3/8 |
| 257 × 257 | 2 | 11.530 (10.781–13.030) | 11.815 (10.997–12.264) | 0.976 | 4/8 |
| 257 × 257 | 4 | 7.109 (6.294–9.424) | 7.360 (6.347–11.919) | 0.966 | 4/8 |
| 257 × 257 | 8 | 7.072 (5.741–7.348) | 7.127 (6.799–11.777) | 0.992 | 3/8 |
| 1025 × 1025 | 1 | 52.324 (46.417–114.472) | 54.088 (48.239–88.370) | 0.967 | 3/8 |
| 1025 × 1025 | 2 | 28.442 (24.123–159.698) | 27.083 (23.247–34.704) | 1.050 | 5/8 |
| 1025 × 1025 | 4 | 15.680 (12.343–77.412) | 13.237 (12.248–86.931) | 1.185 | 5/8 |
| 1025 × 1025 | 8 | 12.594 (11.740–13.626) | 13.882 (12.128–44.654) | 0.907 | 2/8 |
| 2049 × 1537 | 1 | 86.639 (75.999–103.851) | 90.145 (79.055–184.788) | 0.961 | 3/8 |
| 2049 × 1537 | 2 | 70.977 (60.629–200.227) | 90.780 (69.863–262.610) | 0.782 | 2/8 |
| 2049 × 1537 | 4 | 71.234 (59.050–163.359) | 71.713 (59.855–147.794) | 0.993 | 5/8 |
| 2049 × 1537 | 8 | 78.857 (61.696–114.897) | 74.449 (67.901–124.873) | 1.059 | 4/8 |

On the smallest grid, the per-step version had a lower median at every
thread count. On the largest grid with eight threads, the persistent
version had a lower median but each version won four rounds.

## Best measured time on each grid

The serial baseline is the Exercise 21 nested-loop subroutine. Speedups use
its median divided by the best median for each OpenMP build. Both
OpenMP versions and the baseline were measured in the same experiment.

| Grid | Serial (ms) | Ex22 threads | Ex22 speedup | Ex23 threads | Ex23 speedup |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 18.780 | 8 | 2.66× | 8 | 2.64× |
| 1025 × 1025 | 45.742 | 8 | 3.63× | 4 | 3.46× |
| 2049 × 1537 | 89.311 | 2 | 1.26× | 4 | 1.25× |

## Why can a persistent region be slower?

Exercise 22 enters a parallel region on each update, but the runtime
can retain workers between regions. Exercise 23 removes repeated region
entry and exit. It still synchronises after the row updates and again
after one thread has finished the edges and exchanged the arrays.
Other threads wait while the selected thread does that work.

Both OpenMP versions use subroutines and caller-allocated buffers.
Exercise 22 sets the boundaries before entering each parallel region.
Exercise 23 sets them after the interior update inside `single`.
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
pixi run cmake --build --preset release --target ex21_solution ex22_solution ex23_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-23/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8 \
    --csv build/exercise-23.csv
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
