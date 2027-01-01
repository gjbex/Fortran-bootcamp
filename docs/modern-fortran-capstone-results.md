# Spatial blocking — Does the grid shape matter?

**The default 128 × 32 tile took longer than the ordinary sweep on all
five square grids.** On 4097 × 4097 it took 334 ms versus 252 ms, about
32% longer. The two rectangular grids had lower blocked medians, but the
blocked solver won only four of six rounds on each. Would a different tile
help? The [tile sweep and follow-up](modern-fortran-capstone-tiles.md)
test that question.

> These measurements describe one CPU, compiler, build and set of
> workloads. Cache sizes, system load, compiler decisions and virtualisation
> can change the ranking. Several timing ranges overlap. Repeat the
> experiments on your target system before choosing a traversal.

## One core, two traversals

The [Exercise 21 solver](../source-code/exercise-21/solution/heat_equation.f90)
finishes an entire row before starting the next. The
[blocked solver](../source-code/modern-fortran-capstone/solution/heat_equation.f90)
finishes up to 32 segments of 128 points before moving right. Both use
the same driver, subroutine interface, double precision, stencil, fixed
edges and allocation swaps. Both vary the first index fastest.

Each timing is the median in milliseconds followed by the minimum and
maximum. Speedup divides the Exercise 21 median by the blocked median.
Wins count rounds in which the blocked solver finished sooner. Compare
within a row because grid size, time step and update count vary.

| Columns × rows | Time step | Updates | Exercise 21 (ms) | Blocked (ms) | Speedup | Wins |
|---|---:|---:|---:|---:|---:|---:|
| 257 × 257 | 1e-06 | 500 | 19.247 (19.006–20.828) | 19.688 (19.279–21.115) | 0.978× | 1/6 |
| 1025 × 1025 | 1e-07 | 60 | 52.018 (47.635–78.254) | 54.586 (53.068–83.569) | 0.953× | 2/6 |
| 2049 × 2049 | 5e-08 | 24 | 132.206 (116.177–134.468) | 155.484 (150.174–174.416) | 0.850× | 0/6 |
| 4097 × 4097 | 1e-08 | 12 | 252.236 (239.589–289.755) | 334.193 (308.604–411.494) | 0.755× | 0/6 |
| 65537 × 137 | 1e-10 | 4 | 56.967 (54.779–83.619) | 56.011 (53.964–58.230) | 1.017× | 4/6 |
| 137 × 65537 | 1e-10 | 4 | 60.244 (56.659–77.909) | 50.556 (48.153–96.043) | 1.192× | 4/6 |
| 8193 × 8193 | 2.5e-09 | 6 | 647.482 (514.909–781.688) | 774.437 (720.118–855.545) | 0.836× | 1/6 |

The [84 individual measurements](modern-fortran-capstone-grids.csv)
record seconds. A blank tile width and height identify Exercise 21.

## Why did a larger grid fail to guarantee a benefit?

Consider the 4097 × 4097 case. The two arrays occupy about 256 MiB,
far more than the reported 24 MiB shared L3 cache. Yet three input
rows need only about 96 KiB, well within the reported 1.25 MiB L2 cache
per core. Even the widest square grid needs only about 192 KiB for
those rows. The ordinary sweep can reuse neighbours without keeping
the entire plate in cache.

Blocking adds loop bounds and interrupts long contiguous traversals.
GNU Fortran reported 16-byte vector instructions for the innermost
stencil loop in **both** builds. This rules out a simple explanation
that only the ordinary loop was vectorised. The reports do not measure
how often a vector path ran, cache misses or memory traffic.

### A counterexample to a simple cache prediction

The two rectangular cases have identical element counts and update
counts. Three rows of the wide plate occupy about 1.5 MiB, more than
the reported L2 capacity. The same calculation for the tall plate gives
only 3.2 KiB. Yet the tall plate showed the larger median improvement.

The tall plate has just 135 interior columns, so each row splits into
segments of 128 and 7 points. The wide plate has 65,535 interior columns.
These cases differ in the number of tile transitions, lengths of the
inner loops and the cost of writing strided boundaries. The timings
alone cannot tell us which effect dominated. Try varying the width while
holding the total point count approximately constant.

## Reproduce the comparison

We used Pixi GNU Fortran 16.2.0 with `-O3` on an Intel Core i7-11800H
under WSL2. Linux reported 48 KiB L1 data and 1.25 MiB L2 per core,
24 MiB shared L3 and 64-byte cache lines. Both solvers were serial,
with automatic vectorisation enabled and no OpenMP or automatic
threading flags. Linux `taskset` restricted each process to logical CPU 2.
This does not reserve the core or fix its placement on the host.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex21_solution spatial_solution
lscpu -C
taskset -pc $$
pixi run python source-code/modern-fortran-capstone/benchmark.py \
    --cpu 2 --solution --large --repeats 6 --csv build/spatial-grids.csv
```

Choose an available CPU. Omit `--large` to skip the 8193 × 8193 case
if memory is limited. Its two arrays alone require just over 1 GiB.

The [benchmark](../source-code/modern-fortran-capstone/benchmark.py)
checked both complete fields against Python after seven steps on a
515 × 131 grid, including a one-point corner tile. All checks passed.
It discarded one warm-up per configuration, then shuffled execution
order in each of six rounds with seed 21. Each run used a fresh process.
The timer covered the time loop, including boundary assignments and
swaps. It excluded allocation, initialisation, file I/O and the final
maximum. The maxima agreed within tolerance on every timed run.

Return to the [optional capstone](modern-fortran-capstone.md) or
[investigate tile dimensions](modern-fortran-capstone-tiles.md).
