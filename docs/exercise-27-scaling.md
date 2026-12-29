# Exercise 27 — Does a larger grid improve parallel efficiency?

**Larger grids did not restore eight-thread efficiency on this machine.**
For Exercise 27 it fell from 41.6% on the 1025 × 1025 grid to 16.0% on
2049 × 1537, then stayed near 14–15% on both larger grids. Exercise 26
showed a similar pattern.

On the largest grid, four threads gave Exercise 27 its lowest median
of 526 ms. Eight threads took 574 ms. The two-thread median was 582 ms,
so doubling twice from two to eight threads saved only about 1%.

## How to read the experiment

We repeated a strong-scaling test at four grid sizes. For each size,
all thread counts performed the same number of updates. Let $p$ be
the thread count and $T_p$ the median time for that many threads on
one grid with one program. Speedup is $S_p = T_1/T_p$ and parallel
efficiency is $E_p = S_p/p$, expressed below as a percentage.
The baseline is always the same program running with one thread.

| Grid | Two grids (approx.) | Time step | Updates |
|---|---:|---:|---:|
| 1025 × 1025 | 16 MiB | 1e-7 | 60 |
| 2049 × 1537 | 48 MiB | 5e-8 | 24 |
| 4097 × 4097 | 256 MiB | 1e-8 | 12 |
| 8193 × 8193 | 1024 MiB | 2.5e-9 | 6 |

Each grid point needs two eight-byte temperatures, one per time level.
The smaller time steps keep the explicit scheme stable. Update counts
limit the cost of the experiment, so the grids reach different physical
times. Compare scaling within each grid. The raw elapsed times across
grids cover different amounts of work.

## Exercise 27 with explicit SIMD

| Grid | Threads | Median ms (min–max) | Speedup | Efficiency |
|---|---:|---:|---:|---:|
| 1025 × 1025 | 1 | 71.350 (63.877–84.431) | 1.00× | 100.0% |
| 1025 × 1025 | 2 | 35.564 (30.126–47.799) | 2.01× | 100.3% |
| 1025 × 1025 | 4 | 17.648 (13.407–25.607) | 4.04× | 101.1% |
| 1025 × 1025 | 8 | 21.439 (13.115–33.341) | 3.33× | 41.6% |
| 2049 × 1537 | 1 | 109.211 (91.706–143.422) | 1.00× | 100.0% |
| 2049 × 1537 | 2 | 93.996 (83.109–124.799) | 1.16× | 58.1% |
| 2049 × 1537 | 4 | 94.186 (74.220–151.596) | 1.16× | 29.0% |
| 2049 × 1537 | 8 | 85.345 (82.091–226.633) | 1.28× | 16.0% |
| 4097 × 4097 | 1 | 317.925 (269.211–476.912) | 1.00× | 100.0% |
| 4097 × 4097 | 2 | 269.083 (252.755–434.841) | 1.18× | 59.1% |
| 4097 × 4097 | 4 | 271.633 (232.272–293.840) | 1.17× | 29.3% |
| 4097 × 4097 | 8 | 285.928 (264.992–308.226) | 1.11× | 13.9% |
| 8193 × 8193 | 1 | 678.401 (626.667–1287.953) | 1.00× | 100.0% |
| 8193 × 8193 | 2 | 581.659 (465.092–644.766) | 1.17× | 58.3% |
| 8193 × 8193 | 4 | 526.416 (487.123–551.755) | 1.29× | 32.2% |
| 8193 × 8193 | 8 | 573.707 (547.359–671.413) | 1.18× | 14.8% |

## Exercise 26 with compiler-selected vectorisation

| Grid | Threads | Median ms (min–max) | Speedup | Efficiency |
|---|---:|---:|---:|---:|
| 1025 × 1025 | 1 | 70.305 (56.565–90.332) | 1.00× | 100.0% |
| 1025 × 1025 | 2 | 38.511 (30.165–69.123) | 1.83× | 91.3% |
| 1025 × 1025 | 4 | 16.417 (14.536–32.822) | 4.28× | 107.1% |
| 1025 × 1025 | 8 | 17.877 (14.408–31.357) | 3.93× | 49.2% |
| 2049 × 1537 | 1 | 101.681 (90.241–163.978) | 1.00× | 100.0% |
| 2049 × 1537 | 2 | 101.457 (86.217–108.657) | 1.00× | 50.1% |
| 2049 × 1537 | 4 | 82.364 (73.300–160.087) | 1.23× | 30.9% |
| 2049 × 1537 | 8 | 86.138 (75.460–105.843) | 1.18× | 14.8% |
| 4097 × 4097 | 1 | 328.952 (296.148–428.834) | 1.00× | 100.0% |
| 4097 × 4097 | 2 | 259.035 (219.254–446.888) | 1.27× | 63.5% |
| 4097 × 4097 | 4 | 259.015 (238.796–340.665) | 1.27× | 31.8% |
| 4097 × 4097 | 8 | 287.618 (276.324–349.100) | 1.14× | 14.3% |
| 8193 × 8193 | 1 | 660.023 (555.008–960.577) | 1.00× | 100.0% |
| 8193 × 8193 | 2 | 541.768 (452.012–796.908) | 1.22× | 60.9% |
| 8193 × 8193 | 4 | 570.113 (471.653–615.871) | 1.16× | 28.9% |
| 8193 × 8193 | 8 | 610.569 (514.893–667.124) | 1.08× | 13.5% |

## Interpretation

The machine reports a shared 24 MiB L3 cache. Only the smallest pair
of grids fits in that capacity. Once the grids outgrow the cache, each
sweep can require substantial traffic to and from main memory. More
threads share the available bandwidth. Increasing the grid size gives
each thread more work between barriers but also increases the volume
of data it must move.

The observed plateau is consistent with memory bandwidth saturation.
We did not measure memory traffic or hardware counters, so the timings
alone cannot establish the cause. The ranges overlap in many cases.
Variation in cache behaviour, CPU frequency and host load can also
affect the ratios, including apparent efficiencies above 100%.

## Reproduce the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` under WSL2 on an Intel
Core i7-11800H with eight cores and two hardware threads per core.
The largest run needs just over 1 GiB for the arrays. Choose one
available logical CPU per physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex26_solution ex27_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-27/benchmark.py --solution --large --cpus 0 2 4 6 8 10 12 14 --repeats 6
```

The [benchmark](../source-code/exercise-27/benchmark.py) used the first
$p$ CPU IDs with `OMP_NUM_THREADS` set to $p$, `OMP_DYNAMIC=FALSE`,
`OMP_PROC_BIND=close` and `OMP_PLACES=threads`. It checked multithreaded
bindings and compared all configurations against Python after seven
updates on a 513 × 385 grid. Each configuration received one warm-up
and six measured runs per grid, with order shuffled each round using
seed 21. The timer covered the complete time loop, including team
creation and teardown, and excluded allocation, initialisation and I/O.

The stopping check was active throughout. With `--tolerance 1e-12` all
runs reached the requested step limit. Final temperature maxima and
maximum rates agreed within the driver's tolerances on each grid.

These measurements apply to the tested hardware, compiler, runtime
and workloads. Repeat the experiment on your own system before choosing
a thread count.

Continue with [Exercise 28](exercise-28.md) to test the bandwidth hypothesis.
Return to [Exercise 27](exercise-27.md) or the
[original SIMD comparison](exercise-27-results.md).
