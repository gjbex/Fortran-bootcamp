# Exercise 32 — Can a correct parallel mean change between runs?

**20 minutes of teaching and 20 minutes of practice.** Read a snapshot,
compute its mean temperature and count points in eight temperature
ranges. Compare two ways of combining floating-point sums. Decide
which results should match exactly and which need a tolerance.

## Predict the results

Start with the [small snapshot from Exercise 13](../source-code/exercise-13/example.txt).
Include all points, even the cold edges. Let $T_{i,j}$ be the stored
temperature at column $i$ and row $j$, with $N_x$ columns and $N_y$ rows.
The arithmetic mean of the samples is

$$
\overline{T} = \frac{1}{N_x N_y}
\sum_{j=1}^{N_y}\sum_{i=1}^{N_x} T_{i,j}.
$$

A histogram stores one integer count per range. The supplied
`bin_index` function assigns values exactly on a boundary to the
higher bin. The first and last bins include values outside the
usual temperature range.

| Fortran bin | Temperature range | Count in the small snapshot |
|---:|---|---:|
| 1 | Below 0.25 | 16 |
| 2 | From 0.25 up to 0.5 | 1 |
| 3 | From 0.5 up to 0.75 | 1 |
| 4 | From 0.75 up to 1 | 0 |
| 5 | From 1 up to 1.25 | 2 |
| 6 | From 1.25 up to 1.5 | 0 |
| 7 | From 1.5 up to 1.75 | 0 |
| 8 | At least 1.75 | 0 |

The counts sum to 20. The four nonzero values sum to 2.75, so the
mean is 0.1375. Why would checking only the sum of the bins miss an
incorrect treatment of the point at exactly 0.5?

## Two kinds of addition

In [Exercise 31](exercise-31.md) each thread had one private counter.
With `reduction(+:histogram)`, OpenMP applies the reduction to **every
element**. Each thread can increment its own copy of any bin. OpenMP
combines corresponding bins at the end. Initialise the original array
to zero before each scan because its values also participate in the sum.
For the same input and bin assignments, integer addition gives the same
counts in any order as long as they fit in the integer type.

Floating-point addition rounds intermediate results. In ordinary
double precision, adding 1 to 10,000,000,000,000,000 rounds back to the
large number. Adding two ones together first preserves their contribution.
The same effect can change the last few bits when summing temperatures
of much more modest size.

OpenMP can group additions differently as the team size, row ownership
or order of combining partial sums changes. Even a static assignment of
rows leaves the combination order unspecified. A race-free program can
therefore give slightly different means.

## Your task

Edit [skeleton/main.f90](../source-code/exercise-32/skeleton/main.f90).
It already computes both statistics serially. Keep the two computations
in a single pass through the field for each method.

1. **Ordinary reduction.** In `ordinary_sum`, parallelise the outer row
   loop with `parallel do`, `default(none)` and `schedule(runtime)`.
   Share `field` and `team`. Make `i` and the bin index `k` private.
   Add `reduction(+:total,histogram)`. Close the parallel loop.
2. **Fixed row sums.** In `fixed_sum`, parallelise the same loop but
   reduce only `histogram`. Share `row_sums` and make `subtotal`
   private. Keep its reset inside the row loop. Each row has one writer,
   even if the schedule changes. The thread assigned row 1 records the
   actual team size.
3. **Fixed final order.** After the parallel region, replace
   `sum(row_sums)` with a serial loop. Start the total at zero and add
   row sums in increasing row order. Why would storing one partial sum
   per thread instead of per row make the answer depend on the team size?

The fixed method uses one extra double per row and a serial finish.
Its grouping stays the same when work moves between threads. This
assumes the same executable, floating-point environment and evaluation
order within each row. Aggressive reassociation or a different compiler
can change the result. A repeatable answer can still have rounding error.

## Build and check

From the repository root with Fortran OpenMP enabled, run

```sh
pixi run configure
pixi run build ex32 ex32_solution
export OMP_NUM_THREADS=4 OMP_DYNAMIC=false OMP_SCHEDULE=static
./build/debug/bin/ex32 source-code/exercise-13/example.txt
pixi run python source-code/exercise-32/benchmark.py --check ./build/debug/bin/ex32
pixi run test -R ex32
```

The starter reports one thread until you parallelise it. The Python
check exercises both methods on three fields, including exact bin edges,
with 1, 2 and 4 threads. It tests every bin exactly, both means within
tolerance and the fixed mean bit for bit within each field. CTest runs
the same check on the [solution](../source-code/exercise-32/solution/main.f90).

Now try a less regular collection of floating-point values.

```sh
pixi run solve --nx 1025 --ny 1025 --dt 1e-7 --steps 10 -o build/ex32.txt
OMP_SCHEDULE=dynamic,1 ./build/debug/bin/ex32 build/ex32.txt --repeats 5
```

The `bits` column prints the 64 bits of the mean as 16 hexadecimal
digits using Fortran's `transfer` intrinsic. Compare lines by method
because the driver alternates their order. A run with identical results
does not guarantee that the ordinary reduction will always repeat.

## Benchmark

On Linux with `taskset`, select one available logical CPU per physical
core. Replace the example CPU IDs after checking the first two commands.

```sh
lscpu -e=CPU,CORE,SOCKET
taskset -pc $$
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex32 ex32_solution
pixi run python source-code/exercise-32/benchmark.py --cpus 0 2 4 6 8 10 12 14
```

The [benchmark](../source-code/exercise-32/benchmark.py) uses your
`ex32` by default. Add `--solution` to measure the supplied version.
Compare the number of distinct patterns, maximum absolute error and
median elapsed time for each team and schedule. Can two methods have
the same number of patterns and different errors? How much does fixing
the addition order cost on your machine?

See the [measured results](exercise-32-results.md). As an extension,
consider how increasing the bin count affects private storage and
the work required to combine the histograms.

Continue with [Exercise 33](exercise-33.md) to decide where threads
need to wait when computing several fields from the same snapshot.
