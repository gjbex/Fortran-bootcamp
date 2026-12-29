# Exercise 34 extension — Scheduling a triangular plate

**Filtering empty tiles helped static and cyclic worksharing in all four
grid and team combinations.** The fastest approach depended on the
workload. Active tasks had the lowest median on the smaller grid with
eight threads. On the larger grid, dense `dynamic,1` had the lowest
median with both team sizes.

These results apply to the tested hardware, compiler, runtime, placement,
tile order and dimensions. Each configuration has six measurements.
Several ranges overlap and some runs have large outliers. Repeat the
experiment locally before choosing a scheduling policy.

## How to read the tables

Each entry is the median elapsed time in milliseconds with the minimum
and maximum in parentheses. Lower is faster. Compare across a row to
isolate the choice of tile list for one schedule. Compare down a column
within one team size to see how scheduling affects that list.

### 1025 × 1025 grid

| Threads | Policy | Dense (ms) | Active (ms) |
|---:|---|---:|---:|
| 4 | `static` | 10.811 (10.383–12.369) | 6.808 (6.306–12.297) |
| 4 | `static,1` | 9.967 (9.631–20.527) | 8.638 (8.026–11.583) |
| 4 | `dynamic,1` | 7.710 (7.292–8.057) | 7.765 (7.391–9.185) |
| 4 | `tasks` | 12.805 (10.405–14.277) | 7.716 (7.402–8.666) |
| 8 | `static` | 10.695 (9.444–14.534) | 8.461 (7.118–10.206) |
| 8 | `static,1` | 9.919 (7.287–12.553) | 8.286 (6.918–29.050) |
| 8 | `dynamic,1` | 6.733 (5.134–11.561) | 7.266 (5.054–19.641) |
| 8 | `tasks` | 7.765 (7.110–10.389) | 6.309 (5.322–8.840) |

With four threads, filtering reduced the task median from 12.805 to
7.716 ms, about 40%. Active tasks won all six rounds against dense
tasks. Active static worksharing was faster still at 6.808 ms.
With eight threads the active task median was 6.309 ms, compared with
6.733 ms for dense dynamic scheduling. The ranges overlap.

### 4097 × 4097 grid

| Threads | Policy | Dense (ms) | Active (ms) |
|---:|---|---:|---:|
| 4 | `static` | 65.917 (57.004–74.410) | 56.200 (47.473–58.903) |
| 4 | `static,1` | 72.713 (64.081–81.243) | 52.188 (47.234–59.487) |
| 4 | `dynamic,1` | 46.637 (46.237–52.555) | 49.571 (46.728–57.081) |
| 4 | `tasks` | 59.689 (54.515–80.279) | 61.698 (55.175–77.070) |
| 8 | `static` | 57.258 (51.863–72.409) | 52.773 (47.483–71.661) |
| 8 | `static,1` | 63.092 (59.351–67.435) | 49.984 (45.190–64.777) |
| 8 | `dynamic,1` | 47.546 (46.057–50.473) | 47.875 (40.267–52.230) |
| 8 | `tasks` | 54.185 (52.013–86.670) | 53.996 (49.064–57.248) |

Dynamic worksharing can move quickly past empty entries and request
more work. With eight threads its two medians differed by less than
1% and each list won three rounds. The explicit task medians also
differed by less than 1%. Removing nearly half the entries did not
halve the computational work. Both lists update exactly the same active
points, and dense enumeration skips the stencil on empty tiles.

## Why cyclic worksharing can still be uneven

On the smaller grid, eight tile columns and eight threads make the
dense `static,1` pattern repeat on every tile row. Thread 0 always
takes the leftmost column, where most points are active. Thread 7
always takes the rightmost, where most points are cold. The empty
tiles still occupy positions in the rotation. Removing them changes
which thread receives each subsequent tile.

The following counts come from the geometry of the owned rectangles
and the static assignments. They count active **output** points for
one three-step group, excluding halo work. They are not timing samples.

| List and policy | Fewest points on a thread | Most points on a thread |
|---|---:|---:|
| Dense, contiguous equal blocks | 8,128 | 121,793 |
| Dense, cyclic | 8,001 | 122,688 |
| Active, contiguous equal blocks | 51,040 | 71,648 |
| Active, cyclic | 56,033 | 68,448 |

For example, the first interior row has no active points and the last
has 1,022. Count each tile's active points by summing its active row
lengths. Distribute these tile counts in list order either in equal
blocks or in rotation. All four assignments total 522,753 points.
This illustrates why equal numbers of tile entries need not imply
equal computational work. Timings also include memory access, scheduling,
synchronisation and task creation. They cannot isolate those costs.

## Experimental setup

| Grid | Time step | Steps | Three-step groups | Dense entries per group | Active entries per group |
|---|---:|---:|---:|---:|---:|
| 1025 × 1025 | 1e-7 | 60 | 20 | 256 | 144 |
| 4097 × 4097 | 1e-8 | 12 | 4 | 4,096 | 2,112 |

All eight variants use the same triangular stencil, 128 × 32 tiles,
SIMD inner loops and three-step blocking. The timer includes building
the list once, team creation and teardown, all tile and halo work,
and synchronisation. It excludes grid allocation, initialisation,
precomputing row limits, checking results and file I/O.

We used GNU Fortran 16.2.0 with `-O3 -fopenmp` and GNU libgomp under WSL2
on an Intel Core i7-11800H. CPU IDs 0, 2, 4 and 6 were used for the
four-thread run, adding 8, 10, 12 and 14 for eight threads. This
selected one logical CPU per physical core. The driver set
`OMP_NUM_THREADS` to the team size, `OMP_DYNAMIC=FALSE`,
`OMP_PLACES=threads` and `OMP_PROC_BIND=close`. It verified team sizes
and multithreaded worker bindings. Each team size ran separately.
The driver shuffled all eight variants each round with a random
generator seeded with 34. One discarded warm-up per variant and grid
preceded six measured rounds.

Full snapshots from all variants matched Exercise 30 on six test cases
at each team size. The driver also checked list lengths, cold points,
metadata and the final maxima of timed runs. The [192 raw timings](exercise-34-triangle.csv)
are in seconds. See the [extension instructions](exercise-34-triangle.md#benchmark)
for the commands to reproduce the experiment.
