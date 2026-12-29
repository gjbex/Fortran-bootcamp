# Exercise 26 — Separate versus fused stencil and reduction

**Fusion reduced median time by 15% to 37% across the 12 cases tested.**
The largest improvement came on the 2049 × 1537 grid with eight threads.
The median fell from 105.116 to 65.739 ms. These measurements apply
only to the system, software and workloads below. Other machines,
compilers, thread placements and runs may give different rankings.

## Equal-thread comparison

Each cell gives the median time in milliseconds with the minimum and
maximum in parentheses. The ratio divides the Exercise 25 median by
the Exercise 26 median at the same thread count. A ratio above one
favours fusion. Wins count rounds in which Exercise 26 finished faster.

| Grid | Threads | Ex25 separate (ms) | Ex26 fused (ms) | Ex25 / Ex26 | Ex26 wins |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 1 | 38.731 (36.279–50.877) | 25.246 (23.824–34.112) | 1.534 | 8/8 |
| 257 × 257 | 2 | 18.444 (18.311–20.807) | 13.577 (12.331–15.768) | 1.359 | 8/8 |
| 257 × 257 | 4 | 11.991 (10.992–39.396) | 8.048 (6.768–13.983) | 1.490 | 7/8 |
| 257 × 257 | 8 | 8.995 (8.196–25.992) | 7.634 (7.044–8.392) | 1.178 | 7/8 |
| 1025 × 1025 | 1 | 84.592 (77.484–247.916) | 55.984 (50.818–119.513) | 1.511 | 7/8 |
| 1025 × 1025 | 2 | 41.065 (39.412–109.335) | 27.638 (25.774–50.256) | 1.486 | 7/8 |
| 1025 × 1025 | 4 | 20.317 (18.464–29.529) | 15.531 (12.727–58.196) | 1.308 | 6/8 |
| 1025 × 1025 | 8 | 16.653 (12.988–26.447) | 13.427 (12.493–39.108) | 1.240 | 5/8 |
| 2049 × 1537 | 1 | 139.626 (131.878–209.039) | 94.332 (83.118–117.957) | 1.480 | 8/8 |
| 2049 × 1537 | 2 | 107.139 (97.863–137.451) | 69.868 (60.098–100.296) | 1.533 | 8/8 |
| 2049 × 1537 | 4 | 94.598 (87.155–101.517) | 67.699 (56.675–103.543) | 1.397 | 6/8 |
| 2049 × 1537 | 8 | 105.116 (90.921–148.693) | 65.739 (60.604–73.292) | 1.599 | 8/8 |

## What changed?

Both versions use a persistent team, static row scheduling and alternating
double-precision grids. Exercise 25 scans the old and new grids again
after updating the interior. Exercise 26 uses the values already at hand
and removes one implicit barrier. The one-thread gains show that waiting
for other threads cannot explain the whole improvement. The timings
alone cannot separate memory traffic, synchronisation and compiler
optimisations. Fusing a reduction can also make vectorisation harder.

On the largest grid, increasing the fused team from two to eight threads
saved only about 6% of the median time. On the middle grid at eight
threads, fusion won just five rounds out of eight. Repeat the experiment
before drawing conclusions about small differences.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3` and OpenMP under WSL2 on an Intel
Core i7-11800H. Linux reported eight cores with two hardware threads
each. Choose one available logical CPU per core on your own system.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex25_solution ex26_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-26/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8
```

| Grid | Time step | Updates |
|---|---:|---:|
| 257 × 257 | 1e-6 | 500 |
| 1025 × 1025 | 1e-7 | 60 |
| 2049 × 1537 | 5e-8 | 24 |

The [driver](../source-code/exercise-12/benchmark_auto.py) set
`OMP_NUM_THREADS` to 1, 2, 4 or 8, used the first matching number of
CPU IDs, and set `OMP_DYNAMIC=FALSE`, `OMP_PLACES=threads` and
`OMP_PROC_BIND=close`. The runtime confirmed distinct bindings for
each multithreaded team. All eight configurations matched the Python
field after seven updates on a 513 × 385 grid.

Each configuration had one discarded warm-up per grid and eight
measured runs. The driver shuffled the order each round with seed 21.
The timer covered the time loop including team creation and teardown.
It excluded allocation, initialisation, reporting and file I/O.
With `--tolerance 1e-12`, every run performed the reduction on every
step and reached its step limit. Final temperature maxima and maximum
rates agreed within the driver's tolerances.

Return to [Exercise 26](exercise-26.md).
