# Exercise 24 — Alternating grids versus a shared swap

**Alternating grids gave the largest relative improvement on the
1025 × 1025 plate with four threads.** The median dropped from 21.961
to 14.188 ms, about 35% less time. On the largest grid the medians
were close at four and eight threads. These results apply to the tested machine, compiler,
OpenMP runtime and workload. Other systems and runs can give different
timings and rankings.

## Equal-thread comparison

Exercise 23 uses `single` to set the edges and swap allocations after
each stencil update. Exercise 24 keeps both sets of edges fixed and
alternates the arguments passed to one interior stencil. Both use a
persistent team, static row scheduling and a barrier after each sweep.

Each time is the median in milliseconds followed by the observed
minimum and maximum. The ratio divides the Exercise 23 median by the
Exercise 24 median at the same thread count. Values above one favour
Exercise 24. Wins count rounds in which Exercise 24 took less time.
The [216 individual timings](exercise-24-results.csv) are in seconds.

| Grid | Threads | Ex23 swap (ms) | Ex24 alternating (ms) | Ex23 / Ex24 | Ex24 wins |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 1 | 24.146 (20.931–33.309) | 19.513 (18.357–28.048) | 1.237 | 7/8 |
| 257 × 257 | 2 | 13.371 (11.127–17.068) | 10.792 (9.141–14.320) | 1.239 | 7/8 |
| 257 × 257 | 4 | 8.880 (7.596–11.793) | 6.562 (5.230–8.622) | 1.353 | 7/8 |
| 257 × 257 | 8 | 8.065 (7.591–9.746) | 5.780 (4.056–7.229) | 1.395 | 8/8 |
| 1025 × 1025 | 1 | 78.899 (62.107–106.211) | 69.060 (63.097–141.855) | 1.142 | 6/8 |
| 1025 × 1025 | 2 | 39.674 (28.319–55.326) | 43.408 (28.309–151.804) | 0.914 | 3/8 |
| 1025 × 1025 | 4 | 21.961 (15.717–40.275) | 14.188 (12.915–30.612) | 1.548 | 8/8 |
| 1025 × 1025 | 8 | 15.280 (13.747–22.356) | 12.128 (11.133–27.019) | 1.260 | 7/8 |
| 2049 × 1537 | 1 | 119.430 (98.941–130.279) | 107.736 (86.754–121.709) | 1.109 | 6/8 |
| 2049 × 1537 | 2 | 99.380 (76.145–112.821) | 92.608 (79.205–110.941) | 1.073 | 6/8 |
| 2049 × 1537 | 4 | 89.515 (75.881–103.048) | 86.962 (79.056–103.343) | 1.029 | 4/8 |
| 2049 × 1537 | 8 | 89.813 (80.616–101.616) | 89.606 (82.446–107.299) | 1.002 | 3/8 |

On the smallest grid Exercise 24 won at least seven of eight rounds at
every thread count. On the largest grid with eight threads, the medians
differed by only 0.2 ms and Exercise 24 won three rounds.

## Best measured time on each grid

The serial baseline uses the Exercise 21 subroutine. Speedup divides
its median by the lowest median for each OpenMP build. We measured
all versions together to avoid comparing timings from different days.

| Grid | Serial (ms) | Ex23 threads | Ex23 speedup | Ex24 threads | Ex24 speedup |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 20.336 | 8 | 2.52× | 8 | 3.52× |
| 1025 × 1025 | 74.849 | 8 | 4.90× | 8 | 6.17× |
| 2049 × 1537 | 112.576 | 4 | 1.26× | 4 | 1.29× |

A barrier can cost a larger fraction of a short update than of a
long one. That is consistent with the results on the smallest grid.
This comparison also removes repeated edge writes and changes the
procedure interface. It cannot isolate the cost of the barrier.
Both versions already avoided copying a whole grid during the swap.

## Repeat the experiment

We used GNU Fortran 16.2 with `-O3` and OpenMP under WSL2 on an Intel
Core i7-11800H. Linux reported eight cores with two hardware threads
each. We selected one logical CPU per core. The first requested number
of IDs was used for each run with `OMP_DYNAMIC=FALSE`,
`OMP_PLACES=threads` and `OMP_PROC_BIND=close`.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_solution ex23_solution ex24_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-24/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8 \
    --csv build/exercise-24-results.csv
```

Choose CPU IDs available on your machine. The
[shared benchmark driver](../source-code/exercise-12/benchmark_auto.py)
verified all nine configurations against Python after seven updates on
a 513 × 385 grid. The runtime confirmed distinct CPU bindings for
teams of 2, 4 and 8.

| Grid | Time step | Updates |
|---|---:|---:|
| 257 × 257 | 1e-6 | 500 |
| 1025 × 1025 | 1e-7 | 60 |
| 2049 × 1537 | 5e-8 | 24 |

Each configuration received one discarded warm-up per grid and eight
measured runs. The driver shuffled the order each round using a fixed
seed. The timer covered the complete time loop, including parallel
region entry and exit. It excluded allocation, initialisation, final
field reporting and file I/O. All timed maxima agreed within tolerance.

Return to [Exercise 24](exercise-24.md).
