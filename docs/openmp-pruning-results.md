# Early termination — do tasks help?

Try the [early termination exercise](openmp-pruning.md) before reading the results.

**Pruning helped substantially. Explicit tasks had no consistent advantage
over loop scheduling.** In natural order on eight threads, tasks went from
80.65 ms to 42.30 ms with a shared bound, a 1.91× speedup. The median for
guided scheduling was 38.56 ms and for dynamic scheduling 40.79 ms. Their
ranges overlapped the task range. With a fixed bound, tasks had the lowest
median for two of the three orders. With a shared bound, guided scheduling
led for natural and centre-first order, and cyclic scheduling led for the
shuffled order.

The answer depends on the alternative. Pairing runs by round and order
with a shared bound, tasks beat contiguous static scheduling in **17 of
18** comparisons, dynamic scheduling in **8 of 18** and guided scheduling
in **6 of 18**. These counts describe the observed runs. They are not a
significance test. For this search I would try guided or dynamic scheduling
before adding a task producer.

**These numbers apply only to this machine, input and run.** Six repetitions
show considerable variation. CPU placement, system load, OpenMP runtime,
virtualisation, observation times, heater location and measurement noise
can all change the outcome. A single permutation says little about
random order in general.

## What changed the amount of work?

Every measured run found candidate 40 at (7/16, 9/16). The control always
performed 252 observation intervals. On this 129 × 129 grid each interval
has 64 steps over 127 × 127 interior points, or 1,032,256 stencil updates.

* **Fixed bound.** Starting at the plate centre (candidate 32) cost 99
  intervals, natural order (candidate 1) cost 135 and the shuffle
  (candidate 23) cost 214. With a given seed all policies did exactly
  the same work. This is the cleanest comparison of scheduling costs.
  Even here the seed controls how much work is available to balance.
* **Shared bound.** With one static worker in natural order the search
  completed five simulations and stopped 58 early. It used 101 intervals,
  saving 60% of the updates. With eight workers, guided scheduling took
  90–111 intervals across the six rounds and tasks took 109–112. Threads
  can reach promising candidates sooner or continue less promising ones
  before an improved bound becomes visible.
* **Load distribution.** In natural order with a shared bound, static
  scheduling had a smaller ratio of maximum to mean interval count than
  tasks (1.13 versus 1.23), yet took longer. Intervals measure stencil
  work. They omit allocation, initialisation, waiting, task creation and
  differences in how quickly workers execute. A balanced count alone
  does not guarantee a short runtime.

For a concrete speedup comparison, guided scheduling in natural order
with eight workers improved from 73.39 to 38.56 ms through pruning.
Comparing 155.33 ms for one static worker using the shared bound with
38.56 ms gives 4.03×. The latter comparison includes a change in work
and scheduling policy. Use the fixed bound to hold the work constant.

## Reading a run

![Six finished scores and 57 grey pruned cells. The lower plots show how many intervals each candidate needed, the thread assignments and the resulting loads.](openmp-pruning.png)

This separate eight-thread task run took 112 intervals. The six coloured
cells in the score map are the only fully evaluated candidates. A grey
cell can have an excellent first reading and still lose later. The residuals
at the winner are at round-off scale. Thread zero's bar includes the four
serial seed intervals. Worker assignments and even the grey cells can
change on the next run.

## Reproduce the experiment

From the repository root on Linux, select one allowed CPU per physical
core. These were the commands and IDs used for the benchmark and figure.

```sh
cap=source-code/openmp-capstone
pixi run cmake --preset release
pixi run cmake --build --preset release --target heater_search_solution
pixi run python "$cap/benchmark_pruning.py" --solution --grid 129 --repeats 6 \
    --cpus 0 2 4 6 8 10 12 14 --csv build/pruning.csv
pixi run python "$cap/reference.py" generate build/sensors129.txt --grid 129
OMP_NUM_THREADS=8 OMP_DYNAMIC=FALSE OMP_PROC_BIND=close OMP_PLACES=threads \
    taskset -c 0,2,4,6,8,10,12,14 ./build/release/bin/heater_search_solution \
    tasks build/sensors129.txt build/pruned.txt shared natural
pixi run python "$cap/visualize.py" build/sensors129.txt build/pruned.txt \
    --truth 7 9 -o build/pruned.png
```

The host was an Intel Core i7-11800H running Linux under WSL2. Pixi
supplied GNU Fortran 16.2.0 with `-O3` and `-fopenmp`. The guest reported
eight cores with two logical CPUs each. The benchmark restricts processes
to the first one or all eight selected CPUs, sets `OMP_PLACES=threads`
and `OMP_PROC_BIND=close`, disables dynamic team sizing, sets the thread
limit to the team size and allows one active level. Guest affinity cannot
guarantee placement on the host.

One discarded round preceded six measured rounds. Each round shuffled
54 configurations using a seeded generator (35). The candidate shuffle
is separate and fixed across runs. Each invocation used a fresh process.
The internal wall clock includes ordering, the serial seed where applicable,
team creation, allocation, initialisation, sweeps, sampling, scoring,
synchronisation and final selection. It excludes process startup, file I/O
and validation. All modes accumulate scores one observation at a time.
Compare with the `off` control here for the same kernel and timing conditions.

Each run checked the team size, original coordinates, winner, computed
predictions, accumulated scores and skipped readings against the expected
format and exhaustive NumPy predictions. Relative and absolute tolerances
were $10^{-10}$ and $10^{-12}$. Every partial score exceeded the final
winning score. The fixed-bound and one-thread static searches also matched
the predicted stopping intervals.

## All measurements

The [raw CSV](openmp-pruning.csv) contains 324 timed searches, including
per-thread interval counts and total updates. Each table reports medians
over six runs with minimum–maximum time in parentheses. A half interval
or half candidate denotes the midpoint of two central counts.
**Static (1)** uses a single worker. All other entries use eight.

Imbalance is the maximum interval count divided by the mean across the
team, calculated per run before taking the median. A value of 1 means
equal counts. We subtract the four serial seed intervals from worker zero
for this ratio only. Timings, total work, the raw CSV and plot include
the seed.

### Natural order

| Bound | Policy | Time in ms (range) | Intervals | Completed | Pruned | Imbalance |
|---|---|---:|---:|---:|---:|---:|
| off | static (1) | 293.26 (276.13–330.13) | 252 | 63 | 0 | 1.00 |
| off | static | 98.68 (73.96–130.43) | 252 | 63 | 0 | 1.02 |
| off | cyclic | 92.26 (76.38–121.15) | 252 | 63 | 0 | 1.02 |
| off | dynamic | 77.39 (70.11–106.40) | 252 | 63 | 0 | 1.14 |
| off | guided | 73.39 (68.54–90.13) | 252 | 63 | 0 | 1.14 |
| off | tasks | 80.65 (70.62–93.58) | 252 | 63 | 0 | 1.14 |
| fixed | static (1) | 187.00 (161.33–240.20) | 135 | 10 | 53 | 1.00 |
| fixed | static | 55.62 (52.60–62.75) | 135 | 10 | 53 | 1.22 |
| fixed | cyclic | 59.46 (47.56–76.41) | 135 | 10 | 53 | 1.28 |
| fixed | dynamic | 50.67 (41.51–71.07) | 135 | 10 | 53 | 1.19 |
| fixed | guided | 47.78 (45.79–51.02) | 135 | 10 | 53 | 1.28 |
| fixed | tasks | 49.03 (44.18–69.74) | 135 | 10 | 53 | 1.28 |
| shared | static (1) | 155.33 (129.19–266.12) | 101 | 5 | 58 | 1.00 |
| shared | static | 51.48 (46.68–81.07) | 113.5 | 6 | 57 | 1.13 |
| shared | cyclic | 39.04 (37.56–44.73) | 104 | 6 | 57 | 1.19 |
| shared | dynamic | 40.79 (37.25–46.70) | 107 | 6 | 57 | 1.24 |
| shared | guided | 38.56 (35.62–51.36) | 97.5 | 4.5 | 58.5 | 1.18 |
| shared | tasks | 42.30 (37.52–47.65) | 110.5 | 6 | 57 | 1.23 |

### Centre first

| Bound | Policy | Time in ms (range) | Intervals | Completed | Pruned | Imbalance |
|---|---|---:|---:|---:|---:|---:|
| off | static (1) | 324.29 (299.32–405.44) | 252 | 63 | 0 | 1.00 |
| off | static | 78.44 (70.97–90.63) | 252 | 63 | 0 | 1.02 |
| off | cyclic | 78.95 (73.09–101.06) | 252 | 63 | 0 | 1.02 |
| off | dynamic | 79.92 (66.07–106.68) | 252 | 63 | 0 | 1.14 |
| off | guided | 79.81 (75.91–85.01) | 252 | 63 | 0 | 1.14 |
| off | tasks | 76.76 (64.02–116.26) | 252 | 63 | 0 | 1.14 |
| fixed | static (1) | 134.98 (123.36–286.08) | 99 | 4 | 59 | 1.00 |
| fixed | static | 43.26 (39.36–63.15) | 99 | 4 | 59 | 1.43 |
| fixed | cyclic | 40.75 (38.88–54.29) | 99 | 4 | 59 | 1.35 |
| fixed | dynamic | 39.60 (32.92–54.60) | 99 | 4 | 59 | 1.18 |
| fixed | guided | 44.27 (34.88–48.34) | 99 | 4 | 59 | 1.18 |
| fixed | tasks | 36.29 (33.33–101.30) | 99 | 4 | 59 | 1.31 |
| shared | static (1) | 135.38 (109.57–206.40) | 87 | 3 | 60 | 1.00 |
| shared | static | 50.58 (42.74–72.03) | 96 | 3 | 60 | 1.22 |
| shared | cyclic | 46.62 (33.45–67.08) | 89.5 | 4 | 59 | 1.31 |
| shared | dynamic | 39.93 (32.10–50.69) | 92 | 3 | 60 | 1.23 |
| shared | guided | 34.01 (31.54–36.25) | 89 | 2.5 | 60.5 | 1.19 |
| shared | tasks | 36.57 (33.91–42.51) | 93.5 | 3 | 60 | 1.22 |

### Shuffled

| Bound | Policy | Time in ms (range) | Intervals | Completed | Pruned | Imbalance |
|---|---|---:|---:|---:|---:|---:|
| off | static (1) | 332.70 (298.31–468.85) | 252 | 63 | 0 | 1.00 |
| off | static | 82.05 (77.58–187.69) | 252 | 63 | 0 | 1.02 |
| off | cyclic | 89.95 (74.66–134.84) | 252 | 63 | 0 | 1.02 |
| off | dynamic | 77.91 (66.61–93.88) | 252 | 63 | 0 | 1.14 |
| off | guided | 81.84 (74.69–95.22) | 252 | 63 | 0 | 1.14 |
| off | tasks | 78.80 (72.72–104.10) | 252 | 63 | 0 | 1.14 |
| fixed | static (1) | 274.08 (252.48–283.35) | 214 | 43 | 20 | 1.00 |
| fixed | static | 77.53 (74.06–82.97) | 214 | 43 | 20 | 1.14 |
| fixed | cyclic | 73.22 (61.80–135.09) | 214 | 43 | 20 | 1.14 |
| fixed | dynamic | 74.27 (67.06–130.24) | 214 | 43 | 20 | 1.14 |
| fixed | guided | 70.45 (66.34–110.68) | 214 | 43 | 20 | 1.18 |
| fixed | tasks | 66.57 (63.30–84.23) | 214 | 43 | 20 | 1.22 |
| shared | static (1) | 138.42 (108.54–207.99) | 87 | 7 | 56 | 1.00 |
| shared | static | 46.82 (40.22–67.24) | 110 | 11 | 52 | 1.24 |
| shared | cyclic | 37.26 (33.63–54.00) | 93 | 7 | 56 | 1.26 |
| shared | dynamic | 37.91 (34.13–46.68) | 95 | 8 | 55 | 1.17 |
| shared | guided | 48.03 (42.09–72.88) | 132.5 | 13 | 50 | 1.24 |
| shared | tasks | 42.58 (32.91–94.42) | 93 | 6.5 | 56.5 | 1.26 |
