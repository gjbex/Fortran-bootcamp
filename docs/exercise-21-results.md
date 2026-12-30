# Exercise 21 — Function and subroutine benchmark results

**Neither interface won consistently across all three grids.** In two
runs of 24 rounds each, the subroutine's median ranged from about 8%
faster to 2% slower than the array-valued function. These numbers apply
to the tested system and build. Compiler optimisations, hardware, grid
size and system load can change the outcome.

The [four-way comparison](exercise-21-compilers.md) repeats this experiment
with GNU and Intel Fortran and examines the Intel caller's generated code.

## Time spent in the time loop

The first run gave the following median times in milliseconds with
the observed minimum and maximum in parentheses. Both programs use
double precision, the same five-point stencil and the same loop order,
with the first array index varying fastest.

| Grid | Steps | Time step | Function (ms) | Subroutine (ms) | Subroutine wins |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 30,000 | 1e-6 | 14.373 (12.904–20.380) | 14.291 (12.614–19.259) | 13/24 |
| 1025 × 1025 | 20 | 1e-7 | 23.505 (19.883–35.104) | 23.319 (16.966–42.198) | 10/24 |
| 2049 × 1537 | 8 | 5e-8 | 39.341 (29.232–73.891) | 37.855 (28.932–46.426) | 17/24 |

Dividing by the number of steps gives the average cost of one update
of the whole plate in the median run. Throughput counts millions of
interior grid points updated per second.

| Grid | Function (µs/step) | Subroutine (µs/step) | Function (Mpoints/s) | Subroutine (Mpoints/s) |
|---|---:|---:|---:|---:|
| 33 × 25 | 0.479 | 0.476 | 1,488 | 1,497 |
| 1025 × 1025 | 1,175.25 | 1,165.95 | 890 | 898 |
| 2049 × 1537 | 4,917.63 | 4,731.88 | 639 | 664 |

## Did the result repeat?

The second run used the same executables, grids and step counts.
Each ratio is the subroutine median divided by the function median.

| Grid | Function (ms) | Subroutine (ms) | First ratio | Second ratio | Second run wins for subroutine |
|---|---:|---:|---:|---:|---:|
| 33 × 25 | 13.551 (12.755–19.733) | 13.828 (12.796–23.574) | 0.99 | 1.02 | 11/24 |
| 1025 × 1025 | 20.877 (15.862–34.806) | 19.234 (15.170–25.230) | 0.99 | 0.92 | 19/24 |
| 2049 × 1537 | 35.201 (28.907–65.999) | 35.199 (29.451–46.537) | 0.96 | 1.00 | 15/24 |

The largest grid illustrates why a repeat matters. The subroutine's
roughly 4% advantage in the first run shrank to about 0.006% in the
second. On the middle grid the subroutine had a lower median both
times, but won only 10 of 24 paired rounds in the first run. Comparing
the two medians and counting wins answer different questions.

## Did the function create a temporary grid?

For this particular assignment, **GNU Fortran passed the destination
directly to the function**. In the optimised compiler dump the data
pointer of the function result descriptor points at the first element
of `next_temperature`. The call is followed by the buffer exchange
without a full-grid copy. The subroutine receives the destination
directly as its second argument. Both stencil loops were vectorised
using 16-byte vectors with an unroll factor of two.

This explains why a large extra memory transfer need not appear in
the timings. A more complex expression, overlapping arrays or a
non-contiguous output section can lead to different generated code.
An explicit output argument alone does not guarantee a copy-free call.
For this solver, choose the interface that communicates the intended
use most clearly and measure again when the calling pattern changes.

## Repeat the experiment

We used GNU Fortran 16.2 with `-O3` on an Intel Core i7-11800H under
WSL2. The serial programs were pinned to logical CPU 2. Each experiment
discarded one warm-up per executable and grid, then ran each program
first 12 times and second 12 times. Both passed the full-field Python
check on a 17 × 41 grid after seven updates. Their final maxima agreed
within tolerance in every timed round.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_baseline ex21_solution
for run in 1 2; do
    taskset -c 2 pixi run python source-code/exercise-21/benchmark.py --solution --repeats 24
done
```

Choose an available CPU or omit `taskset -c 2` when pinning is unavailable.
See [Exercise 21](exercise-21.md) for the timing boundaries.

### Inspect the compiler output

After building both release targets, the following GNU Fortran commands
produce separate diagnostic files without altering the benchmark binaries.

```sh
mkdir -p build/ex21
for target in ex21_baseline ex21_solution; do
    if [ "$target" = ex21_baseline ]; then
        driver=source-code/exercise-12/solution/main.f90
        kernel=source-code/exercise-06/solution/heat_equation.f90
    else
        driver=source-code/exercise-21/solution/main.f90
        kernel=source-code/exercise-21/solution/heat_equation.f90
    fi
    pixi run gfortran -O3 -std=f2018 -Warray-temporaries \
        -fdump-tree-optimized=build/ex21/$target.dump \
        -Ibuild/release/source-code/exercise-21/$target/modules \
        -Ibuild/release/source-code/command_line/modules \
        -Ibuild/release/source-code/snapshot_io/modules \
        -c "$driver" -o build/ex21/$target.o
    pixi run gfortran -O3 -std=f2018 -fopt-info-vec-optimized \
        -Jbuild/ex21 -c "$kernel" -o build/ex21/$target-kernel.o
done
```

Find the call to `advance` in each dump and trace the destination
argument back to its storage. In the function version, look for the
assignment to the result descriptor's `.data` component. Generated
variable names can change with compiler version. An absence of
temporary-array warnings by itself is insufficient evidence.
