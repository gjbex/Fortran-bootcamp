# Exercise 23 — Persistent versus per-step OpenMP regions

**Keeping one team for the whole time loop helped most on the
1025 × 1025 grid with four threads.** The median fell from 18.300 to
16.184 ms, an 11.6% reduction. The persistent version was faster in
five of eight rounds there. On the largest grid the per-step version
had the lower median at four and eight threads.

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
| 257 × 257 | 1 | 23.154 (20.972–30.468) | 23.788 (21.326–32.857) | 0.973 | 3/8 |
| 257 × 257 | 2 | 13.357 (12.151–21.280) | 12.250 (11.203–17.367) | 1.090 | 5/8 |
| 257 × 257 | 4 | 8.684 (6.709–21.600) | 7.783 (6.867–16.125) | 1.116 | 6/8 |
| 257 × 257 | 8 | 8.125 (7.087–9.779) | 7.735 (6.857–23.584) | 1.050 | 5/8 |
| 1025 × 1025 | 1 | 67.748 (60.101–139.989) | 71.432 (51.358–84.953) | 0.948 | 5/8 |
| 1025 × 1025 | 2 | 33.147 (26.755–88.064) | 33.142 (25.945–45.266) | 1.000 | 5/8 |
| 1025 × 1025 | 4 | 18.300 (13.711–35.901) | 16.184 (12.961–24.567) | 1.131 | 5/8 |
| 1025 × 1025 | 8 | 13.875 (12.464–38.085) | 13.626 (12.442–35.682) | 1.018 | 6/8 |
| 2049 × 1537 | 1 | 107.091 (99.625–139.825) | 105.167 (100.488–131.463) | 1.018 | 5/8 |
| 2049 × 1537 | 2 | 92.424 (80.527–116.002) | 92.384 (78.999–132.277) | 1.000 | 4/8 |
| 2049 × 1537 | 4 | 82.076 (79.017–96.386) | 84.481 (77.717–97.985) | 0.972 | 4/8 |
| 2049 × 1537 | 8 | 88.545 (76.119–106.039) | 90.381 (77.533–99.813) | 0.980 | 3/8 |

At four threads the smallest grid also favoured the persistent version.
Its median was 10.4% lower and it won six rounds. At two threads on
the middle and largest grids, the differences were below 0.05 ms.
Both ratios round to 1.000.

## Best measured time on each grid

The serial baseline is the Exercise 12 nested-loop solver with an
array-valued function. Speedups use
its median divided by the best median for each OpenMP build. Both
OpenMP versions and the baseline were measured in the same experiment.

| Grid | Serial (ms) | Ex22 threads | Ex22 speedup | Ex23 threads | Ex23 speedup |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 19.687 | 8 | 2.42× | 8 | 2.55× |
| 1025 × 1025 | 64.052 | 8 | 4.62× | 8 | 4.70× |
| 2049 × 1537 | 106.807 | 4 | 1.30× | 4 | 1.26× |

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
pixi run cmake --build --preset release --target ex12_baseline ex22_solution ex23_solution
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
