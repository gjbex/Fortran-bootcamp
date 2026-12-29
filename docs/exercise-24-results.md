# Exercise 24 — Alternating grids versus a shared swap

**Alternating grids gave the clearest improvement on the smallest
plate.** At four threads the median dropped from 7.821 to 5.235 ms,
about 33% less time. On the largest grid neither approach won
consistently. These results apply to the tested machine, compiler,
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

| Grid | Threads | Ex23 swap (ms) | Ex24 alternating (ms) | Ex23 / Ex24 | Ex24 wins |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 1 | 21.356 (20.319–24.564) | 18.364 (17.529–23.597) | 1.163 | 7/8 |
| 257 × 257 | 2 | 11.678 (10.802–13.103) | 9.434 (9.208–11.300) | 1.238 | 8/8 |
| 257 × 257 | 4 | 7.821 (6.562–11.689) | 5.235 (5.007–9.393) | 1.494 | 7/8 |
| 257 × 257 | 8 | 6.950 (6.714–7.140) | 5.405 (5.220–5.644) | 1.286 | 8/8 |
| 1025 × 1025 | 1 | 51.499 (46.799–157.306) | 45.169 (41.011–60.460) | 1.140 | 6/8 |
| 1025 × 1025 | 2 | 28.339 (23.450–105.156) | 23.712 (21.239–31.827) | 1.195 | 6/8 |
| 1025 × 1025 | 4 | 13.911 (12.343–30.245) | 11.615 (10.857–31.498) | 1.198 | 6/8 |
| 1025 × 1025 | 8 | 11.952 (11.555–13.620) | 10.624 (10.211–16.929) | 1.125 | 6/8 |
| 2049 × 1537 | 1 | 94.809 (78.694–130.700) | 101.816 (79.859–230.018) | 0.931 | 3/8 |
| 2049 × 1537 | 2 | 90.050 (66.649–223.955) | 97.986 (84.054–129.918) | 0.919 | 4/8 |
| 2049 × 1537 | 4 | 80.297 (58.472–88.788) | 75.633 (68.823–99.550) | 1.062 | 4/8 |
| 2049 × 1537 | 8 | 85.497 (66.629–105.415) | 85.889 (62.373–105.851) | 0.995 | 5/8 |

On the middle grid Exercise 24 won six of eight rounds at every thread
count. The largest grid shows why looking at both measures helps.
At four threads the median favoured Exercise 24, but each version
won four rounds. At eight threads the two medians differed by less
than 1%. Several runs were much slower than their medians.

## Best measured time on each grid

The serial baseline uses the original explicit loops. Speedup divides
its median by the lowest median for each OpenMP build. We measured
all versions together to avoid comparing timings from different days.

| Grid | Serial (ms) | Ex23 threads | Ex23 speedup | Ex24 threads | Ex24 speedup |
|---|---:|---:|---:|---:|---:|
| 257 × 257 | 19.042 | 8 | 2.74× | 4 | 3.64× |
| 1025 × 1025 | 47.083 | 8 | 3.94× | 8 | 4.43× |
| 2049 × 1537 | 91.483 | 8 | 1.07× | 4 | 1.21× |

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
pixi run cmake --build --preset release --target ex12_baseline ex23_solution ex24_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-24/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8
```

Choose CPU IDs available on your machine. The
[shared benchmark driver](../source-code/exercise-12/benchmark_auto.py)
verified all nine configurations against Python after seven updates on
a 513 × 385 grid. The runtime confirmed distinct CPU bindings for
teams of 2, 4 and 8. Separate four-thread debug runs produced identical
text snapshots for Exercises 23 and 24 at steps 0, 1, 2, 7, 8, 99 and 100.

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
