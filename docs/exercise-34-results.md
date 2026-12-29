# Exercise 34 — Explicit tile tasks versus static worksharing

**Neither approach won consistently.** With eight threads, tasks
reduced the median time by about 12% on the smallest grid and increased
it by about 16% on the middle grid. On the largest grid the medians
differed by less than 0.2%, and the two versions split the six rounds
evenly.

These measurements apply to the tested hardware, compiler, OpenMP
runtime, thread placement, grid sizes and task granularity. Other
systems and runs can give different rankings. Several timing ranges
overlap. Repeat the experiment locally before choosing an implementation.

## Equal-thread comparison

Each timing is the median in milliseconds followed by the minimum and
maximum. The ratio divides the Exercise 29 median by the Exercise 34
median at the same thread count. Values above one favour tasks. Wins
count rounds in which the task version finished faster.

| Grid | Threads | Ex29 static (ms) | Ex34 tasks (ms) | Ex29 / Ex34 | Task wins |
|---|---:|---:|---:|---:|---:|
| 1025 × 1025 | 1 | 61.202 (50.824–75.345) | 52.163 (49.199–60.168) | 1.173 | 5/6 |
| 1025 × 1025 | 2 | 30.505 (24.103–35.158) | 29.939 (24.445–35.305) | 1.019 | 3/6 |
| 1025 × 1025 | 4 | 12.677 (11.854–17.995) | 14.237 (13.438–19.479) | 0.890 | 2/6 |
| 1025 × 1025 | 8 | 12.005 (11.668–12.473) | 10.566 (9.481–13.211) | 1.136 | 5/6 |
| 2049 × 1537 | 1 | 67.225 (65.017–68.582) | 72.929 (68.134–104.064) | 0.922 | 1/6 |
| 2049 × 1537 | 2 | 43.466 (38.725–60.942) | 48.786 (46.393–52.446) | 0.891 | 2/6 |
| 2049 × 1537 | 4 | 29.028 (25.001–35.541) | 31.638 (30.037–33.156) | 0.918 | 2/6 |
| 2049 × 1537 | 8 | 26.793 (26.491–28.757) | 30.958 (28.922–36.361) | 0.865 | 0/6 |
| 4097 × 4097 | 1 | 183.884 (183.444–233.745) | 205.808 (183.672–293.400) | 0.893 | 1/6 |
| 4097 × 4097 | 2 | 107.065 (104.430–136.963) | 141.153 (130.919–164.770) | 0.759 | 0/6 |
| 4097 × 4097 | 4 | 97.138 (89.964–99.854) | 95.059 (93.847–101.973) | 1.022 | 4/6 |
| 4097 × 4097 | 8 | 88.407 (82.983–110.656) | 88.269 (80.275–124.476) | 1.002 | 3/6 |

On the middle grid, static worksharing had the lower median at every
thread count. With eight threads it won all six rounds. On the largest
grid, tasks were slower in all six two-thread rounds but competitive
with four and eight threads. A small difference in medians alone is
weak evidence for changing the implementation.

## How much work goes into a task?

Both solvers use 128 × 32 output tiles, the same private scratch arrays
and SIMD loops, and three updates per group. Only the last tile in
each direction can be short. The task counts include those partial tiles.

| Grid | Time step | Steps | Tiles per group | Groups | Total tasks |
|---|---:|---:|---:|---:|---:|
| 1025 × 1025 | 1e-7 | 60 | 8 × 32 | 20 | 5,120 |
| 2049 × 1537 | 5e-8 | 24 | 16 × 48 | 8 | 6,144 |
| 4097 × 4097 | 1e-8 | 12 | 32 × 128 | 4 | 16,384 |

In Exercise 29 the team shares the tile loops statically and waits at
the end of each worksharing loop. In Exercise 34 one thread generates
the tasks and waits for its children after each group. The runtime
can assign ready tiles to available threads. This flexibility costs
time for creation and scheduling and can change which data a thread
finds in cache. With nearly equal tile costs, static assignment already
has a good chance of balancing work.

The experiment measures the whole time loop. It cannot separate task
creation, cache effects, synchronisation and load balance. For this
regular workload, static worksharing remains a reasonable starting
point. A useful follow-up would be to vary the number of tiles per
task while keeping the dimensions of each tile fixed. Changing the
[tile dimensions](exercise-29-tiles.md) also changes halo work and
scratch space.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` and GNU libgomp under
WSL2 on an Intel Core i7-11800H with eight cores and two hardware
threads per core. Select one logical CPU per available physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex29_solution ex34_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-34/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 6 --csv build/ex34.csv
```

The [shared driver](../source-code/exercise-12/benchmark_auto.py) used
the first 1, 2, 4 or 8 CPU IDs with `taskset`, setting `OMP_NUM_THREADS`
accordingly. It used `OMP_DYNAMIC=FALSE`, `OMP_PROC_BIND=close` and
`OMP_PLACES=threads`. Each configuration received one discarded warm-up
per grid and six measured runs. A generator seeded with 21 shuffled the
order each round. The timer covered team creation, all tile processing,
synchronisation and team teardown, excluding initialisation and I/O.

All timed runs omitted `--tolerance` and used multiples of three steps
so every update used the blocked path. The driver verified distinct
multithreaded worker bindings and compared all eight configurations
with Python after seven steps on a 513 × 385 grid. The final maxima
of all timed runs agreed within tolerance. The separate tile tests
compared full snapshots with Exercise 29, including partial tiles and
leftover steps.

See the [144 recorded times](exercise-34.csv) or return to
[Exercise 34](exercise-34.md).

The [triangular plate extension](exercise-34-triangle.md) repeats the
comparison with uneven work and two different ways of listing tiles.
