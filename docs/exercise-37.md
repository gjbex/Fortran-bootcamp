# Exercise 37 — Divide the plate into strips

**20 minutes of teaching and 20 minutes of practice.** Give every interior
row to exactly one MPI process. Initialise only the local part of the
[plate](heat-equation.md) and check it against the Python reference.
Use `--steps 0` throughout. There is no time loop or halo exchange yet.

## Predict the work

In [Exercise 36](exercise-36.md) every rank received the same simulation
parameters. Now each rank uses its own number and the communicator size
to work out which rows it owns. No process needs to send a list of rows.

The global Fortran array has `nx` horizontal points and `ny` vertical
points, including the edges. Split only the second dimension. Each process
keeps the full width, so `temperature(:, j)` is contiguous in memory.
This will make exchanging rows convenient later.

Consider a 9 × 13 plate on four processes. Global rows 1 and 13 are
physical boundaries. How should we distribute the eleven interior rows?

| Rank | First global row | Last global row | Owned rows | Local array shape including ghosts |
|---:|---:|---:|---:|---:|
| 0 | 2 | 4 | 3 | 9 × 5 |
| 1 | 5 | 7 | 3 | 9 × 5 |
| 2 | 8 | 10 | 3 | 9 × 5 |
| 3 | 11 | 12 | 2 | 9 × 4 |

Each rank starts with the integer quotient of the interior row count
divided by the process count. Give one remaining row to each of the
lowest ranks until none remain. This keeps the difference in work to at
most one row. We require at least one owned row per rank so the later
stencil can always exchange a real row with a neighbour.

## Local and global indices

Local arrays start at one, even though MPI ranks start at zero. Each
process reserves one extra row on either side of its block. These are
called **ghost rows**. On rank 1 in the example, the layout is

```text
Local row    Global row    Contents at initialisation
    5             8        Upper ghost, reserved for data from rank 2
    4             7        Owned
    3             6        Owned
    2             5        Owned
    1             4        Lower ghost, reserved for data from rank 0
```

Both ghosts start at zero. At an internal interface that zero is a
placeholder. At the two outer edges of the plate it is the prescribed
boundary temperature. The two edge columns also remain zero.

The initial temperature depends on position on the **whole plate**.
Use the global row index to compute the vertical coordinate and the
local row index to address the array. For example, on rank 1 local row 2
has vertical coordinate `(5 - 1) / 12 = 1/3` in real arithmetic.
The supplied code uses the global grid spacing `params%dy()`.

## Your task

Read the supplied [main program](../source-code/exercise-37/skeleton/main.f90).
It broadcasts the inputs, allocates `temperature(nx, nrows + 2)` and prints
a summary. Make all three changes in the
[starter module](../source-code/exercise-37/skeleton/domain_decomposition.f90).

1. In `row_block`, use the quotient `base` and remainder `extra` to
   compute `nrows`, the number of rows owned by this rank.
2. Compute `first`, the global index of the first owned row. Start at
   global row 2 and count the rows given to lower ranks. How many of
   those ranks received an extra row? The intrinsic `min` is useful here.
3. In `initialise_local`, replace the placeholder for `global_j`. Local
   row `j = 2` maps to `first`. Advance one global row for each local
   row. Keep the existing loop bounds and leave ghost cells untouched
   after zeroing the array.

Neither procedure needs MPI calls. Both use the rank-independent global
grid dimensions or spacings supplied by the caller.

## Build and check

Follow the [MPI setup](building.md#building-and-launching-mpi-exercises).
Run from the repository root before and after editing the starter.

```sh
pixi run build ex37
pixi run mpi 4 ./build/debug/bin/ex37 --nx 9 --ny 13 --dt 0.0001 --steps 0
```

Compare the reports with the table above in any order. The sum covers
only owned rows. For example, rank 1 should report approximately

```text
Rank 1 first=5 last=7 rows=3 sum= 1.4237180258722914E+001
```

Repeat with `--ny 14` for equal blocks and `--ny 6` for one owned row per
rank. With `--ny 5` four processes are too many. Expect one diagnostic and
a nonzero exit code. The supplied driver shares the error status before
any process allocates a field.

Check your executable with the [automated checker](../tests/check_rows.py).

```sh
pixi run python tests/check_rows.py 2 mpiexec -n 2 ./build/debug/bin/ex37
```

The first 2 is the expected process count. The second launches two
processes. Change both to 4 to test more than one extra row. The checker
compares row ranges exactly and local temperature sums approximately
against the corresponding Python slices. It is silent on success.

**Discussion.** Would a correct sum detect two rows exchanged within a
block? No. In the next exercise we will gather the owned rows and compare
the complete field point by point. Why must we leave the ghosts out?

Compare your [module](../source-code/exercise-37/solution/domain_decomposition.f90)
and [driver](../source-code/exercise-37/solution/main.f90) with the solution.
