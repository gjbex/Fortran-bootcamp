# Exercise 33 — What is one fewer barrier worth?

**The clearest benefit came on the smallest grid.** At eight threads,
removing one wait per pass reduced the median from 2.365 to 1.905 µs,
about 19%. The modified version won nine of ten rounds. Even so, a
single thread completed the same work in 1.238 µs with `nowait`.

These timings apply to the tested hardware, compiler, runtime, placement
and loop schedules. Other machines and runs can produce different
timings and rankings. In particular, the larger grids gave mixed results.

## Equal-thread comparison

Each time is the median in **microseconds per pass** followed by the
observed minimum and maximum. One pass computes all three fields.
The ratio divides the baseline median by the `nowait` median at the
same thread count. A ratio above one favours `nowait`. Wins count
rounds in which the modified batch took less time than the baseline.

| Grid | Threads | Baseline (µs) | Nowait (µs) | Ratio | Nowait wins |
|---|---:|---:|---:|---:|---:|
| 33 × 33 | 1 | 1.372 (1.312–1.435) | 1.238 (1.200–1.260) | 1.108 | 10/10 |
| 33 × 33 | 2 | 2.075 (1.973–2.216) | 1.976 (1.902–2.175) | 1.050 | 9/10 |
| 33 × 33 | 4 | 2.322 (2.036–3.097) | 1.985 (1.719–2.122) | 1.170 | 10/10 |
| 33 × 33 | 8 | 2.365 (2.152–3.179) | 1.905 (1.752–2.467) | 1.242 | 9/10 |
| 257 × 257 | 1 | 73.585 (72.479–75.583) | 72.597 (71.344–74.958) | 1.014 | 7/10 |
| 257 × 257 | 2 | 47.375 (45.251–52.568) | 48.549 (45.290–53.821) | 0.976 | 3/10 |
| 257 × 257 | 4 | 37.539 (32.424–112.967) | 35.928 (32.572–44.738) | 1.045 | 8/10 |
| 257 × 257 | 8 | 31.249 (28.909–34.272) | 31.053 (27.989–33.567) | 1.006 | 7/10 |
| 1025 × 1025 | 1 | 3440.279 (3126.567–4584.135) | 3457.780 (3194.199–4381.198) | 0.995 | 4/10 |
| 1025 × 1025 | 2 | 3635.555 (2899.627–4404.227) | 3796.612 (2755.701–5155.316) | 0.958 | 5/10 |
| 1025 × 1025 | 4 | 3145.108 (2475.357–7827.194) | 3106.149 (2607.580–4017.170) | 1.013 | 6/10 |
| 1025 × 1025 | 8 | 2537.126 (1866.175–8441.039) | 2729.635 (1744.155–3806.640) | 0.929 | 4/10 |

On the middle grid the medians at eight threads differed by less
than 1%. On the largest grid the modified version took about 8%
longer at eight threads and won four rounds. The timing ranges
overlap. These data offer little reason to choose a version solely
on performance for the two larger grids.

## Interpreting the comparison

The baseline waits after conductivity, capacity and diffusivity.
The modified code uses `nowait` after both independent loops and
an explicit barrier before division. Both versions wait after the
division to protect the inputs from the next pass. The change removes
**one** team barrier per pass.

The arithmetic and work distribution are the same in both versions.
Each thread computes its own conductivity rows before its capacity
rows. Removing a barrier lets threads progress at different rates.
It does not split the team into two groups or guarantee that the
loops overlap in time.

On a small grid the wait can represent a large fraction of elapsed
time. On the largest grid the four double-precision arrays occupy
about 32 MiB, exceeding the shared 24 MiB L3 cache on this system.
Moving the data may dominate. We did not measure memory traffic or
time waiting at individual barriers. The timing difference includes
any changes in cache behaviour and thread progress.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` and GNU libgomp under
WSL2 on an Intel Core i7-11800H with eight cores and two hardware
threads per core. Select one logical CPU per available physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex33_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-33/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 10
```

The [driver](../source-code/exercise-33/benchmark.py) generated one
temperature snapshot per grid with the Python heat solver using ten
steps of size 1e-7. The Fortran program reused that input throughout
each batch. These passes repeat the post-processing operation and
do not advance the simulation.

| Grid | Passes per timed batch |
|---|---:|
| 33 × 33 | 2,000 |
| 257 × 257 | 150 |
| 1025 × 1025 | 8 |

The driver selected the first 1, 2, 4 or 8 CPU IDs with `taskset`,
setting `OMP_NUM_THREADS` accordingly. It used `OMP_DYNAMIC=FALSE`,
`OMP_PLACES=threads` and `OMP_PROC_BIND=close`. It checked the
actual team size and verified multithreaded worker bindings. Each
producer used `schedule(static)`. The consumer used `schedule(static,1)`
so that a thread could need results produced by another thread.

One process per grid and team size ran one warm-up per method followed
by ten measured rounds, alternating which method ran first. A single
team handled each timed batch. The timer covered parallel region entry,
the team size query, all passes and region exit. It excluded allocation,
clearing the outputs, file I/O, printing and serial checks. Dividing
each batch time by its pass count gives the samples in the table.

The program checked all three fields after every batch. Separate tests
verified the saved arrays and metadata on small square and rectangular
grids. See the [120 paired samples in seconds per pass](exercise-33.csv)
or return to [Exercise 33](exercise-33.md).
