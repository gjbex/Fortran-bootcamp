# Exercise 10 — Does loop order matter?

**Goal** — Predict how far apart successive memory accesses are, change
the traversal order of the five-point stencil and measure the effect
without changing the temperatures. Allow 20 minutes for the introduction
and 20 minutes for the experiment and discussion.

The [Exercise 9 solver](exercise-09.md) can now run different grids without
recompilation. We will compare two serial versions of `advance`. They
perform the same arithmetic on the same points. Only the order in which
they visit those points changes.

**Optional warm-up.** Before changing the loops, [compare Debug and
Release](exercise-10-builds.md) on the same baseline. Then keep both
programs in Release mode for the loop-order experiment.
On Linux x86-64 you can also [compare gfortran and ifx Release builds](exercise-10-compilers.md).

## Follow the addresses

Fortran stores the first index of a contiguous array fastest. For a
4 × 3 array, the numbers below give the positions in memory, counting
from one. Each column in this diagram corresponds to one value of `i`.

| `phi_old(i,j)` | `i = 1` | `i = 2` | `i = 3` | `i = 4` |
|---|---:|---:|---:|---:|
| `j = 3` | 9 | 10 | 11 | 12 |
| `j = 2` | 5 | 6 | 7 | 8 |
| `j = 1` | 1 | 2 | 3 | 4 |

Starting at `phi_old(2,2)`, moving right advances one element. Moving up
advances four. The **stride** is the distance between successive accesses
to the same array expression. For our full grids of `real64` values,
each element occupies eight bytes.

| Inner loop | Stride in elements | Stride in bytes for 1025 horizontal points |
|---|---:|---:|
| `i` | 1 | 8 |
| `j` | `nx` | 8200 |

The north neighbour is far from the centre in memory even in the original
code. But as `i` increases, successive **north neighbours** are adjacent.
The same holds for each of the other four input streams and the output.

Processors fetch adjacent bytes together in cache lines. A stride of one
lets the next few iterations use much of each line immediately. With a
large stride, some of those bytes may be evicted before the next outer
iteration uses them. Predict which traversal will benefit more from a
small grid that fits in cache.

## Build and check

Run the following from the repository root in Bash. Use the optimized
release build for both programs. The baseline uses the original
[numerical module](../source-code/exercise-06/solution/heat_equation.f90).
The [starter](../source-code/exercise-10/skeleton/heat_equation.f90)
initially uses the same loop order.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex10_baseline ex10
pixi run python source-code/exercise-10/benchmark.py
```

1. **Establish the baseline.** The two median times should be similar.
   Record their spread. If the results vary widely, reduce competing
   work on the machine and repeat.
2. **Change one thing.** In `skeleton/heat_equation.f90`, locate the
   nested loops in `advance`. Make `i` the outer loop and `j` the inner
   loop. Keep `i` paired with `nx` and `j` with `ny`. Keep every
   array subscript, stencil expression and boundary assignment unchanged.
   Leave the initialisation loops alone.
3. **Rebuild and repeat.** Run the last two commands again. The script
   checks both complete fields against Python on a 17 × 41 grid before
   timing. A square grid alone could hide exchanged bounds.
4. **Interpret the measurements.** Which grid shows the largest penalty?
   Compare the ratio with the spread you saw before editing. Explain why
   both versions can give the same answer even with different timings.

## What did we time?

The supplied [main program](../source-code/exercise-10/skeleton/main.f90)
uses `system_clock` before and after the time loop. Subtract the starting
tick count from the ending count and divide by ticks per second using
real arithmetic. The interval includes the stencil, its boundary writes
and the allocation swaps. It excludes argument parsing, initialisation,
the final maximum, file output and process startup.

The [benchmark script](../source-code/exercise-10/benchmark.py) runs each
program once to warm up on each grid, then measures six pairs, alternating
which runs first. Timed runs write no snapshots. The script compares the
two reported maxima as an additional check. Record the CPU, compiler,
build options and whether the process was pinned to a core.

| Grid | Two fields, approximately | Steps | Time step | Candidate / baseline median time |
|---|---:|---:|---:|---:|
| 33 × 25 | 13 KiB | 30000 | 1e-6 | |
| 1025 × 1025 | 16 MiB | 20 | 1e-7 | |
| 2049 × 1537 | 48 MiB | 8 | 5e-8 | |

A ratio of 3 means the candidate took three times as long. Compare times
**within each grid**. To compare throughput across grids, use millions of
interior point updates per second. Each step updates
`(nx - 2) * (ny - 2)` points, where `nx` and `ny` include the edges.
The step counts keep the experiment short and the time steps obey the
[stability limit](heat-equation.md#choosing-a-stable-time-step). The runs
do not represent the same final physical time across grids.

## Check your reasoning

The [solution](../source-code/exercise-10/solution/heat_equation.f90)
deliberately uses the strided traversal. Each update reads only the old
field, so the visitation order does not affect its inputs. Keep the
original first-index-inner order for subsequent exercises.

GNU Fortran builds of Exercise 10 use `-fno-loop-interchange` for both
variants to prevent automatic loop interchange. Vectorisation remains
enabled in release mode. Other compilers may reorder the loops. Cache
capacity, prefetching, address translation and generated vector code can
all affect the result. Timings alone cannot identify the cause or
guarantee a particular speed ratio.

To run the completed experiment independently of your edits, use

```sh
pixi run cmake --build --preset release --target ex10_baseline ex10_solution
pixi run python source-code/exercise-10/benchmark.py --solution
```

Run `pixi run test -R ex10` to check the baseline and solution numerically.
The tests impose no speed threshold.

After recording your measurements, compare them with the
[benchmark results on an Intel Core i7-11800H](exercise-10-results.md).

Continue with [Exercise 11 — Array syntax or explicit loops?](exercise-11.md).
