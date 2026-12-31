# Exercise 27 — Does thread pinning help?

**Pinning gave no consistent advantage on this machine.** With four
threads the median time fell by about 8% on the smaller grid and 4% on
the larger one. With eight threads the difference was under 2% on both
grids. The timing ranges overlapped in all six comparisons.

> These measurements apply to the tested system and workload. The Linux
> scheduler, competing jobs, CPU topology, virtualisation and memory
> placement can all affect the outcome. Repeat the test on the machine
> where you intend to run the solver.

## What changes when we pin threads?

The [Exercise 27 solution](../source-code/exercise-27/solution/heat_equation.f90)
uses a persistent OpenMP team, static distribution of rows and SIMD
within each row. The same worker can update the same rows on successive
steps. Staying on one core may let it reuse data in that core's cache.
Binding also limits the scheduler's ability to move work off a busy core.

We gave both runs the same pool of logical CPUs using Linux `taskset`,
with one logical CPU per physical core reported by Linux. For four
threads the pool was `0,2,4,6`.

| Policy | OpenMP settings | CPUs allowed for each worker in the four-thread check |
|---|---|---|
| Unpinned | `OMP_PROC_BIND=false` | Each worker could use any of 0, 2, 4 and 6 |
| Pinned | `OMP_PROC_BIND=close`, `OMP_PLACES=threads` | Worker 0 had CPU 0, worker 1 CPU 2, worker 2 CPU 4 and worker 3 CPU 6 |

This isolates binding within an allocation. Giving just the unpinned
run access to all 16 logical CPUs would also change the available cores
and allow two workers to share one physical core.

## Results

Times are medians in milliseconds with the minimum and maximum in
parentheses. Each pair consists of one run per policy, in random order.
The last column counts pairs in which the pinned run finished sooner.

| Grid | Threads | Unpinned | Pinned | Pinned faster |
|---|---:|---:|---:|---:|
| 1025 × 1025 | 2 | 136.41 (117.56–159.48) | 131.16 (117.99–157.95) | 6/10 |
| 1025 × 1025 | 4 | 77.26 (58.94–101.50) | 70.74 (55.42–96.19) | 6/10 |
| 1025 × 1025 | 8 | 58.80 (54.97–115.90) | 57.67 (55.46–139.60) | 3/10 |
| 4097 × 4097 | 2 | 260.32 (223.36–292.50) | 263.33 (224.40–559.83) | 3/10 |
| 4097 × 4097 | 4 | 265.40 (248.10–298.76) | 254.47 (236.20–295.03) | 8/10 |
| 4097 × 4097 | 8 | 273.09 (263.14–310.56) | 271.86 (261.45–309.83) | 6/10 |

Look at the smaller grid with eight threads. Pinning had a slightly
lower median but won only three pairs. Comparing two medians and
counting wins within pairs answer different questions. Inspect the
[individual timings](exercise-27-pinning.csv) before drawing conclusions.

### Did the workers move?

An affinity mask describes where a thread **may** run. In a separate
eight-thread check on the smaller grid with 4,000 steps, we sampled
the last CPU recorded for each Linux thread (field 39 of
`/proc/PID/task/TID/stat`) roughly every 5 ms while the team was present.
Each worker appeared on just one distinct logical CPU under **both**
policies. Linux can keep workers in place without being asked.
Sampling can miss brief migrations, and WSL2 exposes virtual CPUs.
This observation cannot establish host CPU placement or explain every
timed run.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` under WSL2 on an Intel
Core i7-11800H. Run from the repository root on Linux or WSL.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex27_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-27/benchmark_pinning.py \
    --cpus 0 2 4 6 8 10 12 14 --repeats 10 --csv build/pinning.csv
```

Replace the CPU list with available IDs, choosing one per physical core.
The [benchmark](../source-code/exercise-27/benchmark_pinning.py) takes
the first IDs for each team size. It sets `OMP_DYNAMIC=FALSE` and
`OMP_PLACES=threads` for both policies. Each check uses
`OMP_DISPLAY_AFFINITY=TRUE` to verify the allowed CPUs and compares
the complete 513 × 385 field after seven updates against Python.

Timing excludes initialisation, affinity reporting and file I/O. The
smaller grid uses 240 steps of `1e-7` and the larger uses 12 of `1e-8`.
Both check the maximum rate of change every step with tolerance
`1e-12`. All runs reached the step limit and agreed on the maximum
temperature and final rate within tolerance for each grid. We discarded
one warm-up per configuration before recording ten pairs.

For repeatable [scaling experiments](exercise-27-scaling.md), explicit
binding still makes placement easier to specify and verify. Whether
it improves performance is a separate measurement.
