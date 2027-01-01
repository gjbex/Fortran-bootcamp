# Spatial blocking — Which tile shape would you choose?

**Different shapes worked best on the two grids.** A 32 × 8 tile had the
lowest median on the square plate. A 512 × 16 tile had the lowest median
on the wide plate. In a separate follow-up, each of these shapes again
beat the ordinary traversal on its respective grid.

> These results apply to the tested system and workloads. Choosing the
> fastest of 25 candidates can favour a lucky measurement. The follow-up
> tests two candidates on the same machine. It cannot establish an
> optimal tile for other compilers, processors or grids.

## Sweep 25 shapes

Each cell is the median time in milliseconds over six measured rounds.
Rows give the tile width along the contiguous Fortran index `i`. Columns
give the height along `j`. Lower is faster. We timed Exercise 21 in every
round. Use the baseline from the **same experiment** because system
load can change between runs.

### 1025 × 1025 grid, 60 updates

| Width ↓ / height → | 8 | 16 | 32 | 64 | 128 |
|---:|---:|---:|---:|---:|---:|
| 32 | **59.646** | 59.933 | 63.044 | 92.011 | 99.013 |
| 64 | 63.456 | 72.889 | 68.787 | 87.822 | 82.373 |
| 128 | 62.711 | 68.900 | 85.174 | 90.819 | 77.249 |
| 256 | 66.735 | 68.401 | 76.744 | 83.973 | 92.733 |
| 512 | 75.304 | 78.326 | 79.405 | 80.495 | 77.545 |

The unblocked median was **70.118 ms**, with a range of 48.965–118.669 ms.
The 32 × 8 tile beat it in four of six rounds. The next candidate,
32 × 16, was within 0.3 ms of the lowest median. With this much variation
there is little basis for preferring one of those two shapes.

### 65537 × 137 grid, four updates

| Width ↓ / height → | 8 | 16 | 32 | 64 | 128 |
|---:|---:|---:|---:|---:|---:|
| 32 | 57.377 | 54.430 | 61.492 | 81.183 | 73.572 |
| 64 | 52.167 | 51.687 | 60.524 | 64.921 | 69.304 |
| 128 | 51.220 | 53.124 | 59.324 | 64.196 | 67.131 |
| 256 | 54.157 | 59.184 | 56.573 | 64.711 | 62.122 |
| 512 | 53.433 | **49.667** | 54.236 | 55.103 | 56.260 |

The unblocked median was **59.507 ms**, with a range of 57.446–66.427 ms.
The 512 × 16 tile beat it in all six rounds. At fixed width 512, increasing
the height from 16 to 128 increased the median from 49.667 to 56.260 ms.

Compare 32 × 128 with 512 × 8. Both contain 4,096 points in a full tile.
On the wide grid they took 73.572 and 53.433 ms respectively. Tile area
alone misses the difference in contiguous loop length and how frequently
the traversal switches rows.

## Retest the two candidates

We took the lowest-median shape from each table and measured both against
Exercise 21 on **both** grids in fresh processes. We changed the shuffle
seed to 73 and doubled the measured rounds to twelve. Times are medians
in milliseconds with observed ranges. Speedup is the unblocked median
divided by the blocked median. Wins count faster blocked runs in paired rounds.

| Grid | Tile | Exercise 21 (ms) | Blocked (ms) | Speedup | Wins |
|---|---|---:|---:|---:|---:|
| 1025 × 1025 | 512 × 16 | 61.465 (48.229–92.209) | 67.634 (52.757–101.161) | 0.909× | 3/12 |
| 1025 × 1025 | 32 × 8 | 61.465 (48.229–92.209) | 52.647 (46.221–75.793) | 1.167× | 9/12 |
| 65537 × 137 | 512 × 16 | 61.235 (54.881–71.706) | 53.198 (49.166–60.227) | 1.151× | 12/12 |
| 65537 × 137 | 32 × 8 | 61.235 (54.881–71.706) | 60.574 (52.080–78.858) | 1.011× | 7/12 |

The 512 × 16 tile reduced the wide-grid median by about 13% and won
every round there. On the square grid it took about 10% longer than
Exercise 21. The 32 × 8 tile reduced the square-grid median by about 14%,
but on the wide grid its median was within 2% of the ordinary sweep.
For a workload that varies in shape, first check whether the gains
justify maintaining multiple choices.

## Reproduce the measurements

We used the [same serial build, machine and timing method](modern-fortran-capstone-results.md#reproduce-the-comparison)
as the grid comparison. The square grid used a time step of `1e-7` and
the wide grid `1e-10`. CMake compiled each shape separately with constant
tile dimensions. The 128 × 32 case uses `spatial_solution`. Every variant
passed the full-field Python check, and timed maxima agreed with Exercise 21.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target spatial_tiles
taskset -pc $$
pixi run python source-code/modern-fortran-capstone/benchmark.py \
    --cpu 2 --tiles --repeats 6 --csv build/spatial-tiles.csv
pixi run python source-code/modern-fortran-capstone/benchmark.py \
    --cpu 2 --confirm 32x8 512x16 --seed 73 --repeats 12 --csv build/spatial-confirm.csv
```

Replace 2 with an available CPU. The [312 sweep timings](modern-fortran-capstone-tiles.csv)
and [72 follow-up timings](modern-fortran-capstone-confirm.csv) record
individual runs in seconds.

Return to the [optional capstone](modern-fortran-capstone.md).
