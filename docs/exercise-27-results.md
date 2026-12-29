# Exercise 27 — Does explicit SIMD improve the fused stencil?

**Neither version won consistently.** GNU Fortran already vectorised
both inner loops in Exercise 26. With the stopping check enabled and
eight threads, the medians on both larger grids differed by less than
1%. These results apply only to this machine, compiler, runtime and
workload. Different hardware, compiler options or system load can
change both the timings and the ranking.

## What the compiler generated

Both builds used GNU Fortran 16.2.0 with `-O3 -fopenmp`. The
[vectorisation report](exercise-27.md#check-what-the-compiler-did)
showed 16-byte vectors in both stencil procedures in each solution.
Each vector holds two double-precision values. Disassembly of the
release objects also showed packed double-precision maximum instructions
(`maxpd`) in both versions of `advance_checked`.

This experiment measures the effect of adding SIMD directives to
optimised code. Comparing with a deliberately scalar build would
answer a different question. Both implementations distribute rows
statically across a persistent team and use the same alternating grids.
The SIMD directive on the checked loop explicitly combines lane maxima
for each row. This can change the instructions used for the reduction
even when the vector width stays the same.

## Reading the tables

Times are medians in milliseconds with the observed minimum and maximum
in parentheses. The ratio divides the Exercise 26 median by the Exercise
27 median at the same thread count. Values above one favour Exercise 27.
Wins count rounds in which Exercise 27 finished faster.

## Fused stencil with the stopping check

| Grid | Threads | Ex26 (ms) | Ex27 (ms) | Ex26 / Ex27 | Ex27 wins |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 1 | 24.058 (23.201–33.523) | 25.205 (24.376–27.028) | 0.954 | 1/8 |
| 257 × 257 | 2 | 12.413 (11.950–19.845) | 13.074 (12.726–14.227) | 0.949 | 3/8 |
| 257 × 257 | 4 | 7.671 (6.704–12.822) | 7.332 (6.782–12.867) | 1.046 | 3/8 |
| 257 × 257 | 8 | 8.069 (7.089–8.653) | 7.838 (7.273–10.036) | 1.030 | 4/8 |
| 1025 × 1025 | 1 | 67.675 (57.981–115.290) | 77.813 (59.003–119.121) | 0.870 | 2/8 |
| 1025 × 1025 | 2 | 42.648 (29.152–52.238) | 39.805 (31.263–63.766) | 1.071 | 3/8 |
| 1025 × 1025 | 4 | 15.004 (14.344–21.889) | 18.487 (15.567–41.222) | 0.812 | 2/8 |
| 1025 × 1025 | 8 | 14.662 (12.906–18.582) | 14.569 (13.347–18.432) | 1.006 | 3/8 |
| 2049 × 1537 | 1 | 120.681 (106.864–160.294) | 106.798 (98.852–131.150) | 1.130 | 7/8 |
| 2049 × 1537 | 2 | 88.552 (78.728–114.841) | 98.306 (78.429–133.196) | 0.901 | 3/8 |
| 2049 × 1537 | 4 | 93.111 (71.055–150.805) | 91.367 (88.984–98.341) | 1.019 | 4/8 |
| 2049 × 1537 | 8 | 87.251 (74.258–134.583) | 87.012 (74.463–137.927) | 1.003 | 5/8 |

On the largest grid with one thread, Exercise 27 won seven rounds out
of eight. With two threads on the same grid, Exercise 26 had the lower
median. At four threads on the middle grid, Exercise 27 took about 23%
longer. The wide ranges make individual ratios poor predictors of
performance on another run.

## Fixed steps without the reduction

| Grid | Threads | Ex26 (ms) | Ex27 (ms) | Ex26 / Ex27 | Ex27 wins |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 1 | 21.082 (20.386–24.169) | 20.103 (18.971–34.220) | 1.049 | 5/8 |
| 257 × 257 | 2 | 11.834 (9.847–15.256) | 11.372 (9.812–25.596) | 1.041 | 5/8 |
| 257 × 257 | 4 | 7.878 (5.332–13.519) | 9.465 (5.637–10.480) | 0.832 | 4/8 |
| 257 × 257 | 8 | 6.350 (5.516–7.628) | 6.476 (5.874–8.185) | 0.981 | 2/8 |
| 1025 × 1025 | 1 | 76.524 (62.039–86.461) | 73.480 (63.811–89.670) | 1.041 | 5/8 |
| 1025 × 1025 | 2 | 38.371 (24.816–43.278) | 36.342 (31.333–45.719) | 1.056 | 2/8 |
| 1025 × 1025 | 4 | 14.823 (12.260–23.672) | 15.732 (12.342–25.466) | 0.942 | 4/8 |
| 1025 × 1025 | 8 | 12.340 (11.219–18.006) | 12.861 (11.295–14.475) | 0.959 | 5/8 |
| 2049 × 1537 | 1 | 94.046 (84.148–109.792) | 101.680 (85.470–113.238) | 0.925 | 3/8 |
| 2049 × 1537 | 2 | 89.582 (77.291–96.869) | 81.451 (72.195–95.509) | 1.100 | 8/8 |
| 2049 × 1537 | 4 | 83.815 (68.273–91.340) | 78.610 (70.728–100.724) | 1.066 | 4/8 |
| 2049 × 1537 | 8 | 81.611 (72.883–102.800) | 79.229 (76.190–91.973) | 1.030 | 3/8 |

On the largest grid with two threads, the explicit SIMD version won all
eight fixed-step rounds. Its advantage disappeared when we enabled the
reduction. Consider both paths when deciding whether to keep a directive.
The timings alone cannot tell us how much time went into memory access,
arithmetic or combining lane maxima.

## Repeat the experiment

We used WSL2 on an Intel Core i7-11800H with eight cores and two
hardware threads per core. Select one logical CPU per available core
on your system. Both programs used the same release flags, with no
CPU-specific tuning or fast-math options.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex26_solution ex27_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
bench=source-code/exercise-27/benchmark.py
pixi run python "$bench" --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8
pixi run python "$bench" --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8 --fixed-steps
```

| Grid | Time step | Updates |
|---|---:|---:|
| 257 × 257 | 1e-6 | 500 |
| 1025 × 1025 | 1e-7 | 60 |
| 2049 × 1537 | 5e-8 | 24 |

The [driver](../source-code/exercise-12/benchmark_auto.py) set
`OMP_NUM_THREADS` to 1, 2, 4 or 8 and used that many IDs from the
start of the list. It set `OMP_DYNAMIC=FALSE`, `OMP_PLACES=threads`
and `OMP_PROC_BIND=close`. It verified distinct worker bindings for
multithreaded teams and checked each configuration against Python on
a 513 × 385 grid after seven updates.

Each configuration received one discarded warm-up per grid and eight
measured runs. The driver shuffled the order each round using seed 21.
Timing covered the time loop including team creation and teardown,
excluding allocation, initialisation, reporting and file I/O. Final
temperature maxima agreed within tolerance. With `--tolerance 1e-12`,
all runs reached the step limit and the final maximum rates also agreed.

The [large-grid experiment](exercise-27-scaling.md) explores how
parallel efficiency changes as the working set grows.

Return to [Exercise 27](exercise-27.md).
