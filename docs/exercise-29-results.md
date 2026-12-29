# Exercise 29 — Temporal blocking versus full-grid sweeps

**Three-step tiles helped most when both grids together exceeded the
shared cache.** At eight threads on the 4097 × 4097 grid, median time
fell from 238.408 to 89.013 ms, a 2.68× speedup. At the same thread
count on the 1025 × 1025 grid, the blocked program took 16% longer.

These results apply only to the tested machine, compiler, runtime,
tile dimensions and workloads. Cache sizes, thread placement, system
load and problem dimensions can change the ranking.

## Equal-thread comparison

Times are medians in milliseconds with minimum and maximum in parentheses.
The ratio divides the Exercise 27 median by the Exercise 29 median at
the same thread count. Wins count rounds in which Exercise 29 finished
faster. Each pair solved the same problem for the same number of steps.

| Grid | Threads | Ex27 sweeps (ms) | Ex29 tiles (ms) | Ex27 / Ex29 | Ex29 wins |
|---|---:|---:|---:|---:|---:|
| 1025 × 1025 | 1 | 51.149 (42.838–56.973) | 53.449 (47.298–68.609) | 0.957 | 1/6 |
| 1025 × 1025 | 2 | 25.229 (21.791–37.773) | 28.044 (24.049–32.863) | 0.900 | 2/6 |
| 1025 × 1025 | 4 | 12.594 (10.399–20.648) | 12.401 (11.652–22.722) | 1.016 | 3/6 |
| 1025 × 1025 | 8 | 10.670 (10.222–14.189) | 12.422 (11.439–15.659) | 0.859 | 1/6 |
| 2049 × 1537 | 1 | 87.600 (76.054–105.935) | 74.232 (65.706–84.668) | 1.180 | 4/6 |
| 2049 × 1537 | 2 | 66.952 (63.351–100.604) | 40.637 (37.216–42.820) | 1.648 | 6/6 |
| 2049 × 1537 | 4 | 66.246 (60.845–80.648) | 35.503 (25.850–61.697) | 1.866 | 6/6 |
| 2049 × 1537 | 8 | 67.327 (63.487–94.133) | 27.381 (26.903–31.453) | 2.459 | 6/6 |
| 4097 × 4097 | 1 | 226.633 (215.097–248.054) | 186.639 (179.875–231.042) | 1.214 | 6/6 |
| 4097 × 4097 | 2 | 214.236 (190.295–261.128) | 121.547 (99.946–167.811) | 1.763 | 6/6 |
| 4097 × 4097 | 4 | 220.403 (205.199–232.242) | 93.570 (77.001–106.352) | 2.355 | 6/6 |
| 4097 × 4097 | 8 | 238.408 (225.898–241.592) | 89.013 (84.054–100.352) | 2.678 | 6/6 |

On the largest grid the blocked solver won every round, even with one
thread. With eight threads, its speedup over **its own one-thread run**
was 2.10×, or 26.2% parallel efficiency. Exercise 27 achieved 11.9%.
Blocking improved time to solution, but doubling the blocked team from
four to eight reduced the median by only about 5%.

## The cost of the halo

An interior tile away from the plate edges computes the following
numbers of point updates for three time steps.

| Stage | Rectangle | Point updates |
|---|---:|---:|
| First private array | 132 × 36 | 4,752 |
| Second private array | 130 × 34 | 4,420 |
| Shared output | 128 × 32 | 4,096 |
| Total | | 13,268 |

Three ordinary sweeps of the owned rectangle perform 12,288 updates.
The blocked tile performs 980 extra updates, about 8%. Plate edges
clip the halo. Partial tiles have different overheads. Counting the
extra FLOPs as useful work would reward redundant computation, so we
compare elapsed time for the same simulated updates.

## Connection to the Roofline

The two grids occupy approximately 16, 48 and 256 MiB respectively.
Only the smallest pair fits within the reported 24 MiB shared L3 cache.
On that grid the extra halo work can outweigh the savings from reuse.

In the ideal case the intermediate temperatures stay in cache, while
the old and new shared grids each stream through memory only once per
three steps. Ignoring halo reloads and write allocation, the useful
intensity from [Exercise 28](exercise-28.md) would rise from 10 / 16
to 30 / 16 = 1.875 FLOP per byte. Actual traffic depends on how much
input neighbouring tiles reuse and whether scratch data stays cached.

Blocking also reduces the number of team barriers from three to one
per group and changes the work distribution. These timings are consistent
with improved cache reuse. They cannot isolate the cause of the speedup
or establish a threefold reduction in memory traffic. We did not measure
cache misses or memory transfers directly.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` under WSL2 on an Intel
Core i7-11800H with eight cores and two hardware threads per core.
Choose one available logical CPU per physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex27_solution ex29_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-29/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 6
```

| Grid | Time step | Updates | Three-step groups |
|---|---:|---:|---:|
| 1025 × 1025 | 1e-7 | 60 | 20 |
| 2049 × 1537 | 5e-8 | 24 | 8 |
| 4097 × 4097 | 1e-8 | 12 | 4 |

Both programs used fixed steps without a tolerance and SIMD on the
inner loops. Exercise 27 assigned rows statically. Exercise 29 assigned
128 × 32 tiles statically. The [driver](../source-code/exercise-12/benchmark_auto.py)
selected the first 1, 2, 4 or 8 CPU IDs with `taskset`, setting
`OMP_NUM_THREADS` accordingly, with `OMP_DYNAMIC=FALSE`,
`OMP_PLACES=threads` and `OMP_PROC_BIND=close`.

All eight configurations matched the Python field after seven steps
on a 513 × 385 grid. The driver verified distinct worker bindings for
multithreaded teams and checked that final maxima agreed within tolerance
on every timed grid. Each configuration received one discarded warm-up
and six measured runs per grid, shuffling order each round with seed 21.
Timing included team creation and teardown, scratch work and all halo
updates. It excluded global allocation, initialisation, reporting and I/O.

The [tile dimension experiment](exercise-29-tiles.md) varies width and
height while keeping the three time steps and thread count fixed.

Return to [Exercise 29](exercise-29.md).
