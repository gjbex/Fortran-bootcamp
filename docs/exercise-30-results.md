# Exercise 30 — Which schedule worked best?

**Guided scheduling gave the lowest median time on the triangle with
both four and eight threads.** At eight threads, `guided,1` took 9.092 ms
against 18.170 ms for `static`, almost a twofold speedup. On the square
the best measured policy changed with the team size.

These results apply to the tested hardware, compiler, OpenMP runtime,
workloads and thread placement. Chunk sizes refer to rows, so changing
the grid width also changes the cost of a chunk. Repeat the experiment
on your own system before choosing a schedule.

## Read the measurements

Each time is the median in milliseconds followed by the minimum and
maximum across eight runs. **Max/mean** is the median ratio of the
largest per-thread point count to the team mean on the last sweep.
This count samples one sweep of the 120 timed steps. A thread that finishes its
chunks quickly may request more work, so a ratio above one can coexist
with a short elapsed time.

### Four threads

| Schedule | Square (ms) | Max/mean | Triangle (ms) | Max/mean |
|---|---:|---:|---:|---:|
| `static` | 25.862 (22.303–46.392) | 1.000 | 18.834 (18.151–26.421) | 1.751 |
| `static,1` | 51.966 (39.351–54.391) | 1.000 | 23.364 (19.362–25.685) | 1.003 |
| `static,8` | 36.706 (25.770–54.499) | 1.000 | 13.347 (12.704–15.862) | 1.023 |
| `dynamic,1` | 49.120 (42.262–59.235) | 1.076 | 22.186 (20.222–24.240) | 1.046 |
| `dynamic,8` | 28.053 (23.737–42.839) | 1.125 | 12.716 (12.315–15.737) | 1.057 |
| `guided,1` | 26.237 (21.733–39.023) | 1.041 | 12.159 (11.143–18.475) | 1.051 |
| `guided,8` | 27.549 (23.426–38.705) | 1.213 | 11.805 (11.520–13.235) | 1.048 |

On the square, `static` and `guided,1` split their eight rounds evenly.
Their medians differed by less than 2%. On the triangle, `guided,8`
beat `static` in every round and reduced the median by about 37%.

### Eight threads

| Schedule | Square (ms) | Max/mean | Triangle (ms) | Max/mean |
|---|---:|---:|---:|---:|
| `static` | 22.521 (21.449–36.900) | 1.000 | 18.170 (17.196–34.680) | 1.876 |
| `static,1` | 30.225 (26.241–36.177) | 1.000 | 15.219 (14.275–18.249) | 1.007 |
| `static,8` | 23.981 (21.480–25.463) | 1.000 | 12.709 (11.706–14.915) | 1.055 |
| `dynamic,1` | 31.045 (28.340–37.944) | 1.219 | 15.066 (14.038–16.810) | 1.216 |
| `dynamic,8` | 17.425 (14.738–20.282) | 1.312 | 9.577 (8.948–24.902) | 1.298 |
| `guided,1` | 19.014 (16.983–20.386) | 1.324 | 9.092 (8.022–10.566) | 1.383 |
| `guided,8` | 19.892 (17.852–47.710) | 1.457 | 9.258 (7.632–12.147) | 1.314 |

On the square, `dynamic,8` beat `static` in all eight rounds. Reducing
its chunk size to one increased the median from 17.425 to 31.045 ms.
On the triangle both guided policies beat `static` in every round.
The ranges of the two guided policies overlap substantially.

## Why equal counts can mislead

On the triangle the first interior row has no active points and the
last has 1,023. With eight equal contiguous blocks of 128 rows, the
last thread updates 122,816 points, compared with a team mean of
65,472. Their ratio is about 1.876. The team must wait at the end of
each sweep before using the updated plate.

Cyclic scheduling with `static,1` brought that ratio down to 1.007,
yet `static,8` finished faster. Assigning consecutive rows together
can improve reuse of neighbouring temperatures. With dynamic scheduling
larger chunks can also reduce the number of requests to the runtime.
The experiment does not separate locality, scheduling cost and time
spent waiting. A useful follow-up would be to measure per-thread
completion times before the barrier.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` and GNU libgomp under
WSL2 on an Intel Core i7-11800H with eight cores and two hardware
threads per core. Select one available CPU ID per physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex30_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
bench=source-code/exercise-30/benchmark.py
pixi run python "$bench" --solution --cpus 0 2 4 6 --repeats 8 --csv build/ex30-4.csv
pixi run python "$bench" --solution --cpus 0 2 4 6 8 10 12 14 --repeats 8 --csv build/ex30-8.csv
```

The [benchmark](../source-code/exercise-30/benchmark.py) used a
1026 × 1026 grid with 1,024 interior rows, 120 time steps of size
1e-7 and a persistent team. The square updates 1,048,576 points per
step and the triangle updates 523,776. Both execute the same SIMD
stencil at active points. Compare schedules within each plate shape.

The driver used `taskset`, `OMP_NUM_THREADS` equal to the number of
listed CPUs, `OMP_DYNAMIC=FALSE`, `OMP_PLACES=threads` and
`OMP_PROC_BIND=close`. It varied `OMP_SCHEDULE` for the same executable.
Each team size was measured separately. Within each shape it shuffled
the policies every round using a generator seeded with 30. One discarded
warm-up per policy preceded eight measured runs.

The timer covers team creation, the team size query, all stencil steps,
recording final row ownership and team teardown. It excludes grid setup,
summarising work counts, printing and file output. The driver checked
thread bindings, compared small fields against NumPy, verified static
chunk assignments and checked that final maxima agreed across scheduled
runs for each shape.

[Download the 224 recorded timings and work ratios](exercise-30.csv)
or return to [Exercise 30](exercise-30.md).
