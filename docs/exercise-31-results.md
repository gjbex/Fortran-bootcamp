# Exercise 31 — How much does a shared counter cost?

**The reduction had the lowest median time in all eight comparisons.**
With eight threads and a threshold of 0.5, the atomic counter took
26 times as long as the reduction and the critical region took
170 times as long. Raising the threshold to 1.09 reduced the ratios
to 4.7 and 4.3 respectively.

These measurements apply to the tested system, compiler, runtime,
thread placement and temperature field. The fraction and spatial
distribution of matching points matter. Individual scans were short
and some timing ranges overlap. Repeat the experiment locally before
drawing conclusions about another workload.

## First check correctness

The 1025 × 1025 field contains 1,050,625 points. At the default
threshold of 0.5 the correct count is 375,509. A separate four-thread
release run of `--method race --repeats 4` on this field produced
225,441, 227,330, 227,752 and 220,263. These illustrate a data race.
There is no expected sequence of incorrect values. We excluded this
method from the performance comparison.

Every protected count matched both the Fortran `count` intrinsic and
NumPy's `count_nonzero` exactly. Below, each cell gives the median
elapsed time in milliseconds with the minimum and maximum in parentheses.

## Threshold 0.5 — 375,509 matches (35.74%)

| Threads | Atomic update (ms) | Critical region (ms) | Reduction (ms) |
|---:|---:|---:|---:|
| 1 | 4.2402 (3.4729–4.8764) | 7.1808 (6.6348–10.0489) | 0.7219 (0.5859–0.9990) |
| 2 | 13.3835 (4.8838–18.9507) | 14.7225 (6.8925–24.0104) | 0.4645 (0.2882–0.7788) |
| 4 | 21.1361 (16.8868–23.7269) | 32.8825 (28.1590–38.5766) | 0.4326 (0.2828–0.6597) |
| 8 | 9.0247 (6.0925–12.1255) | 58.7911 (53.8027–61.1099) | 0.3460 (0.1270–0.6470) |

At every match the atomic and critical versions must coordinate
access to the same counter. With eight threads, entering the critical
region 375,509 times cost more than running that version on one thread.
Atomic updates were also slower than their one-thread baseline. Their
cost did not increase monotonically with thread count.

## Threshold 1.09 — 5,478 matches (0.52%)

| Threads | Atomic update (ms) | Critical region (ms) | Reduction (ms) |
|---:|---:|---:|---:|
| 1 | 2.0050 (1.2683–2.5911) | 1.5914 (1.3268–2.4615) | 0.6224 (0.4023–0.8424) |
| 2 | 1.2928 (0.8866–2.3487) | 1.4273 (0.8705–3.0377) | 0.3234 (0.2047–0.6899) |
| 4 | 0.7874 (0.5168–1.3954) | 0.6995 (0.5547–1.0438) | 0.2197 (0.1281–0.6541) |
| 8 | 0.5128 (0.4164–0.5889) | 0.4692 (0.4297–0.6955) | 0.1082 (0.0784–2.0036) |

All versions still inspect every point. The higher threshold leaves
about 69 times fewer shared updates. It also concentrates the matches
in a smaller region, so only some of the statically assigned row
blocks contain hot points. Both effects can reduce contention.

The reduction performs the increments locally and combines partial
results at the end. This is a good fit when only the final count is
needed. The timings include the comparison, loop control and any
compiler optimisations as well as synchronisation. They cannot isolate
the time taken by a single atomic operation or lock acquisition.
For example, the eight-thread reduction at 1.09 ranged from 0.0784
to 2.0036 ms. Treat precise ratios from short timings with caution.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` and GNU libgomp under
WSL2 on an Intel Core i7-11800H with eight cores and two hardware
threads per core. Select one available CPU ID per physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex31_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-31/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 9
```

The [benchmark](../source-code/exercise-31/benchmark.py) generated one
double-precision snapshot with the Python heat solver using ten steps
of size 1e-7. It selected the first 1, 2, 4 or 8 CPU IDs with `taskset`,
set `OMP_NUM_THREADS` accordingly and used `OMP_DYNAMIC=FALSE`,
`OMP_PROC_BIND=close` and `OMP_PLACES=threads`. It checked the reported
team sizes and verified multithreaded CPU bindings.

For each threshold and team size, one process loaded the snapshot,
computed the reference and warmed up each method once. Nine measured
rounds followed, rotating the order so each method ran first, second
and third three times. All versions used static row scheduling and a
64-bit integer counter. The wall-clock timer covered one complete
parallel scan, including parallel region entry and exit. It excluded
snapshot generation, file I/O, serial validation and printing.

See the [216 recorded samples](exercise-31.csv) or return to
[Exercise 31](exercise-31.md).
