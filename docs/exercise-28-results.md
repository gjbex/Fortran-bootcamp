# Exercise 28 — Measuring the heat stencil's Roofline

**The stencil tracked the bandwidth measurement closely.** From one to
eight threads the arithmetic reference rose from 15.64 to 66.10 GFLOP/s.
Useful bandwidth stayed between 12 and 14 GB/s. The stencil achieved
7.60 to 8.74 GFLOP/s, within 6% of the bandwidth estimate at every team
size. Two threads gave the lowest median time in this run.

These measurements apply to the tested machine, compiler, runtime and
workload. Timing ranges overlap. Repeat the experiment locally before
choosing a thread count or drawing conclusions about another system.

![Eight-thread Roofline. The stencil at 0.625 FLOP per useful byte reaches 7.60 GFLOP/s beside the rising bandwidth line. The arithmetic reference is 66.10 GFLOP/s.](exercise-28.png)

## Measured rates and predictions

Each calibration column uses the median of six measured rates. The
stencil rate uses the median elapsed time. The range in parentheses
gives the shortest and longest stencil runs. See the [raw samples](exercise-28.csv).

| Threads | Scale (GB/s) | Arithmetic (GFLOP/s) | Ridge (FLOP/B) | Stencil time (ms) |
|---:|---:|---:|---:|---:|
| 1 | 13.65 | 15.64 | 1.15 | 249.78 (232.93–274.36) |
| 2 | 13.48 | 30.47 | 2.26 | 230.14 (219.41–295.41) |
| 4 | 12.84 | 50.05 | 3.90 | 244.09 (227.45–263.65) |
| 8 | 12.13 | 66.10 | 5.45 | 264.73 (255.47–276.22) |

| Threads | Model (GFLOP/s) | Stencil (GFLOP/s) | Stencil useful GB/s | Stencil / model |
|---:|---:|---:|---:|---:|
| 1 | 8.53 | 8.06 | 12.89 | 94.4% |
| 2 | 8.42 | 8.74 | 13.99 | 103.8% |
| 4 | 8.02 | 8.24 | 13.19 | 102.7% |
| 8 | 7.58 | 7.60 | 12.16 | 100.3% |

## Worked example

For the hypothetical machine in [Exercise 28](exercise-28.md), the
ridge is 80 / 20 = 4 FLOP/B. At 0.625 FLOP/B the model predicts
20 × 0.625 = 12.5 GFLOP/s. Doubling the arithmetic rate would leave
that prediction unchanged.

For the measured eight-thread run, each of the 12 updates to the grid
covers 4095 × 4095 interior points. That gives 201,228,300 point updates.
At 10 FLOPs and 16 useful bytes per point, this represents 2.012283
GFLOP and 3.2196528 GB. Dividing by 0.26473 seconds gives 7.60 GFLOP/s
and 12.16 useful GB/s. At the same intensity the scale benchmark predicts
12.13 × 0.625 ≈ 7.58 GFLOP/s.

The stencil's useful GB/s and GFLOP/s both come from the same clock
measurement. The **independent evidence** is the scale benchmark.
It measures a different loop, with its own cache behaviour, instruction
mix and timing variation. Its median is an empirical reference that
the stencil can exceed slightly. Neither measurement directly counts
main-memory transactions. The results support a bandwidth explanation
for the [earlier scaling plateau](exercise-27-scaling.md), without
establishing the exact cause of every slowdown. This run omits the
earlier stopping check to isolate the stencil.

## What would we try next?

At eight threads the stencil lies well to the left of the ridge.
Raising the horizontal line alone would leave the model estimate
unchanged. One experiment would be to process several time steps on
a cache-sized tile, reusing temperatures before evicting them. If
this reduces main-memory traffic per useful update, the point moves
right on a Roofline based on that traffic. Neighbouring tiles need
overlapping data or a carefully ordered schedule. Include the extra
work and synchronisation when comparing time to solution.

[Exercise 29](exercise-29.md) implements this experiment.

## Reproduce the measurements

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` under WSL2 on an Intel
Core i7-11800H with eight cores, two hardware threads per core and
24 MiB shared L3 cache. Choose one available CPU ID per core.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex27_solution ex28_calibrate
pixi run python source-code/exercise-28/benchmark.py --cpus 0 2 4 6 8 10 12 14 --repeats 6
pixi run python source-code/exercise-28/plot.py build/roofline.csv --threads 8 -o build/roofline.png
```

The [driver](../source-code/exercise-28/benchmark.py) selected the first
1, 2, 4 or 8 IDs with `taskset` and set `OMP_NUM_THREADS` accordingly.
It used `OMP_DYNAMIC=FALSE`, `OMP_PROC_BIND=close` and `OMP_PLACES=threads`.
Each round shuffled team sizes using a random generator seeded with 28.
Each team ran the calibrations followed by the stencil. One warm-up
round preceded six measured rounds.

* The scale loop alternated two arrays of 4097² double-precision
  values for 12 passes. Together they occupy about 256 MiB.
* Each thread performed 250,000 multiply-add sweeps over 1024 private
  doubles. The timer includes private block initialisation and the
  final error check. Both calibration kernels checked their results.
* The fixed-step solver ran 12 steps of size `1e-8` on a 4097 × 4097
  grid. Its timer includes entry to and exit from the parallel region,
  excluding allocation, initialisation and output. All timed maxima
  agreed within tolerance. Before timing, the driver checked worker
  placement for multithreaded teams and compared each team's field
  after seven steps on a 513 × 385 grid with Python.
