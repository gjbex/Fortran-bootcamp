# Exercise 32 — Reproducibility of the mean and histogram

**The ordinary reduction produced 38 distinct mean bit patterns across
160 measured scans. The fixed row order produced one.** All 320
histograms matched the NumPy reference in every bin. The fixed method's
median elapsed time was within 3% of the ordinary method's in each
configuration.

These are observations for this input, hardware, compiler, runtime and
set of runs. The number of distinct answers can change on a repeat run,
even on the same machine. The timings are short and the ranges overlap.
Use local measurements to judge the cost of fixing the addition order.

## What changed in the answer?

For the same 1025 × 1025 snapshot, Python's `math.fsum` divided by the
point count gave a reference mean of 0.40448570199217965. The following
values came from eight threads with static scheduling.

| Method | Mean | Hexadecimal bits |
|---|---:|---|
| Ordinary | 0.4044857019921771 | `3FD9E317FF706259` |
| Ordinary | 0.40448570199217715 | `3FD9E317FF70625A` |
| Ordinary | 0.4044857019921772 | `3FD9E317FF70625B` |
| Fixed | 0.40448570199218015 | `3FD9E317FF706290` |

The three ordinary values are consecutive representable numbers.
Static scheduling can give threads the same rows every time while
OpenMP still combines the partial sums in different orders. With
dynamic scheduling, even the rows in a partial sum can change.

The fixed method always added each row from left to right, then added
the row sums from bottom to top. Its absolute difference from the
reference was about 5.0 × 10⁻¹⁶. Reproducibility and accuracy answer
different questions. The reference itself is a floating-point estimate.

The eight bin counts, from lowest to highest temperature, were
`435440, 239676, 178299, 145116, 52094, 0, 0, 0`. They total
1,050,625 samples. All runs used the same saved input. If two simulations
produce slightly different temperatures on opposite sides of a bin
boundary, the resulting histograms can differ even with correct
integer reductions.

## Timings and variability

Each timing is the median in milliseconds followed by the minimum and
maximum. Both methods computed the mean and the complete histogram in
one scan. Patterns count distinct ordinary means among 20 measured
scans **within that row**. The error column gives the largest absolute
difference between an ordinary mean and the reference. The fixed method
had the same mean across all rows.

| Schedule | Threads | Ordinary (ms) | Fixed (ms) | Patterns | Max error |
|---|---:|---:|---:|---:|---:|
| `static` | 1 | 1.5347 (1.5136–1.7898) | 1.5404 (1.5105–1.6437) | 1 | 3.886e-15 |
| `static` | 2 | 0.7763 (0.7524–0.9528) | 0.7704 (0.7528–0.8780) | 1 | 7.216e-16 |
| `static` | 4 | 0.4672 (0.4176–0.5600) | 0.4807 (0.4215–0.6166) | 1 | 4.441e-15 |
| `static` | 8 | 0.2706 (0.2658–0.3287) | 0.2775 (0.2733–0.3339) | 3 | 2.554e-15 |
| `dynamic,1` | 1 | 1.7675 (1.6226–2.1849) | 1.7766 (1.6267–2.1797) | 1 | 3.886e-15 |
| `dynamic,1` | 2 | 0.8089 (0.7776–0.8918) | 0.8094 (0.7851–0.8844) | 12 | 1.665e-15 |
| `dynamic,1` | 4 | 0.4150 (0.3995–0.5217) | 0.4121 (0.4009–0.5789) | 14 | 4.496e-15 |
| `dynamic,1` | 8 | 0.2272 (0.2250–0.2440) | 0.2321 (0.2272–0.2424) | 14 | 7.216e-16 |

Some patterns occur in more than one configuration, so adding the
pattern counts would overstate the number of unique means. With four
threads, changing from static to dynamic scheduling raised the count
from one to fourteen while the maximum absolute error barely changed.

The fixed method required only 1,025 extra additions in a serial loop
and 8,200 bytes for the row sums. On a tall, narrow grid this serial
work would be a larger fraction of the calculation. Both methods also
pay for histogram updates. These timings do not isolate summation cost.

## Repeat the experiment

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` and GNU libgomp under
WSL2 on an Intel Core i7-11800H with eight cores and two hardware
threads per core. Select one available CPU ID per physical core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex32_solution
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run python source-code/exercise-32/benchmark.py --solution --cpus 0 2 4 6 8 10 12 14 --repeats 20
```

The [driver](../source-code/exercise-32/benchmark.py) generated one
double-precision field with the Python solver after ten steps of
size 1e-7 and stored it with 17 significant digits. It used the first
1, 2, 4 or 8 CPU IDs with `taskset`, setting `OMP_NUM_THREADS`
accordingly. It set `OMP_DYNAMIC=FALSE`, `OMP_PLACES=threads` and
`OMP_PROC_BIND=close`, and varied `OMP_SCHEDULE` as shown above.
It checked the actual teams and multithreaded CPU bindings.

For each configuration one process read the field and warmed up each
method once. The next 20 rounds alternated method order. Timing included
counter resets, the parallel region, reductions, the fixed method's
serial finish and the division. File I/O, allocation of the field and
row sums, printing and validation were outside the timer.

The driver checked each mean against the reference with relative
tolerance 1e-10 and absolute tolerance 1e-12. It checked the hexadecimal
representation, exact bin counts and repeatability of the fixed result.
See the [raw samples](exercise-32.csv) or return to [Exercise 32](exercise-32.md).
