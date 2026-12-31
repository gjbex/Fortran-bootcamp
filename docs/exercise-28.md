# Exercise 28 — Why does the heat stencil stop scaling?

**20 minutes of teaching and 20 minutes of practice.** In the
[large-grid experiment](exercise-27-scaling.md), adding threads barely
helped on grids larger than the shared cache. Does this machine run
out of arithmetic capacity or struggle to move data fast enough?
Make a prediction, measure both rates and place the stencil on a Roofline.

## Count the work

Use the [Exercise 27 solution](../source-code/exercise-27/solution/heat_equation.f90)
without `--tolerance` to isolate `advance_interior`. It performs this
update at horizontal index `i` and row `j`.

```fortran
phi(i, j) = phi_old(i, j) &
    + weight_x * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
    + weight_y * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
```

In each direction, doubling the centre, subtracting, adding the other
neighbour, multiplying by the weight and adding the contribution cost
five floating-point operations (FLOPs). We count **10 FLOPs per update**.
This convention measures algorithmic work. The compiler can reuse the
doubled centre or fuse a multiply and add into one instruction.

## Count the data

Memory bandwidth measures bytes transferred per second. Arithmetic
intensity measures FLOPs per byte. Both depend on **which bytes count**.

* Counting five distinct input values and one output gives 48 bytes per
  point in double precision. Adjacent updates share many of these values.
* If three input rows stay in cache as the stencil advances, each input
  value can serve several updates. For a large grid we approximate the
  useful traffic per sweep by reading each old value once and writing
  each new one once. This gives **16 useful bytes per update**.
* Physical traffic can differ. For example, fetching an output cache line
  before writing it can add another eight bytes per point on average.
  Poor reuse can also increase traffic. Hardware counters would be needed
  to measure actual transfers to and from main memory.

For this exercise let $F$ be the FLOPs per update, $Q$ the useful bytes
per update and $I$ the arithmetic intensity. We use the same byte
convention for the bandwidth measurement and the stencil.

$$
I = F/Q = 10/16 = 0.625\ \text{FLOP/byte}.
$$

## Draw the Roofline

At a given thread count, let $B$ be the measured useful bandwidth in
GB/s and $C$ the measured arithmetic rate in GFLOP/s. Here giga means
one billion. The model estimates attainable performance $P$ in GFLOP/s.

$$
P(I) = \min(B I, C), \qquad I_{\mathrm{ridge}} = C/B.
$$

Plot intensity horizontally and performance vertically on logarithmic
axes. The rising line shows how much arithmetic the memory stream can
support. The horizontal line shows the arithmetic rate. They meet at
the **ridge point** $I_{\mathrm{ridge}}$. To its left the model predicts
a bandwidth limit. To its right the arithmetic rate limits performance.

The [calibration program](../source-code/exercise-28/calibrate.f90)
estimates both lines independently of the stencil.

| Kernel | What it measures | Why this workload |
|---|---|---|
| Scale one array into another | Useful GB/s, counting 8 bytes read and 8 written per element | Alternating two large arrays resembles the stencil's streams. |
| Repeated multiply and add | GFLOP/s, counting two operations per element | Each thread reuses a private 8 KiB block to reduce main-memory traffic. |

These are empirical reference rates. A different loop can exceed them.
In particular, the arithmetic loop still uses cache and executes loop
instructions. It does not measure the processor's theoretical peak.

## Build and check

Use Linux with OpenMP and `taskset`. From the repository root, run

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex27_solution ex28_calibrate
pixi run ctest --preset release -R ex28
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
```

The small CTest run checks the calibration arithmetic. For timing,
select one available logical CPU per physical core. Replace the example
IDs below. The largest pair of arrays occupies about 256 MiB.

```sh
pixi run python source-code/exercise-28/benchmark.py --cpus 0 2 4 6 8 10 12 14
pixi run python source-code/exercise-28/plot.py build/roofline.csv -o build/roofline.png
```

The [benchmark](../source-code/exercise-28/benchmark.py) writes six
samples per team size after a warm-up. The [plot](../source-code/exercise-28/plot.py)
uses the largest team by default. Add `--threads 1` and choose a different
output file to compare one thread. If time or hardware is limited, use
the [recorded samples](exercise-28.csv) in place of `build/roofline.csv`.

## Your investigation

1. **Predict.** Suppose a team sustains 20 GB/s and 80 GFLOP/s. Calculate
   the ridge point and the model estimate for this stencil. Would doubling
   arithmetic throughput alone help?
2. **Check a row by hand.** Let $n_x$ and $n_y$ count all grid points in
   each direction, $s$ the number of steps and $t$ the median stencil
   time in seconds. The number of interior updates is
   $U=(n_x-2)(n_y-2)s$. Use $n_x=n_y=4097$ and $s=12$. Calculate
   $UF/(10^9 t)$ in GFLOP/s and $UQ/(10^9 t)$ in useful GB/s.
3. **Interpret.** Compare these values with the benchmark output.
   `Compute` is $C$, `Ridge` is $C/B$, `Model` is $P(I)$ and
   `Attained` divides the stencil rate by $P(I)$. Which reference rate
   changes most as you add threads? Why might `Attained` exceed 100%?
4. **Decide.** Would you first try wider vectors or reusing data across
   multiple time steps? Explain how the proposed change affects the graph.

Check your reasoning against the [worked example and measurements](exercise-28-results.md).

Try reusing temperatures across time steps in [Exercise 29](exercise-29.md).
