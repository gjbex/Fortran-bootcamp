# Exercise 38 — Gather the initial field on rank zero

**20 minutes of teaching and 20 minutes of practice.** Assemble the strips
from [Exercise 37](exercise-37.md) into one plate on rank zero. Write a
snapshot and compare every temperature with the Python reference. A sum
cannot reveal two rows in the wrong order. A point-by-point check can.

## Where does each strip go?

On a 9 × 13 plate, four ranks own 3, 3, 3 and 2 interior rows respectively.
`MPI_Gather` expects the same receive count from every rank. `MPI_Gatherv`
lets the root specify a separate count and displacement for each sender.

Imagine the global array laid out in memory, starting at `phi_global(1,1)`.
In Fortran the first index varies fastest, so the nine values of each
row are consecutive. The first nine elements are the cold bottom edge.
Where should the first contribution start?

| Source rank | Global rows | Owned rows | Receive count | Displacement |
|---:|---:|---:|---:|---:|
| 0 | 2–4 | 3 | 27 | 9 |
| 1 | 5–7 | 3 | 27 | 36 |
| 2 | 8–10 | 3 | 27 | 63 |
| 3 | 11–12 | 2 | 18 | 90 |

The displacement counts how many elements precede the strip in the receive
buffer. Here the unit is one `MPI_DOUBLE_PRECISION` value. For example,
four complete rows precede rank 1, so its displacement is `4 * 9 = 36`.
The final strip ends immediately before the nine values of the top edge.

## Read the starter

The [starter](../source-code/exercise-38/skeleton/main.f90) calls the
[decomposition module](../source-code/exercise-37/solution/domain_decomposition.f90)
from Exercise 37. Only rank zero allocates a complete `phi_global(nx,ny)` field.
It sets the field to zero so the two physical boundary rows can stay
untouched. Other ranks supply small allocated placeholders for the receive
arguments that MPI ignores on those ranks.

The root can reconstruct each sender's ownership with `row_block` because
all ranks use the same decomposition. The arrays `counts` and `displs`
start at index zero to match MPI ranks. The temperature arrays still start
at one.

## Your task

1. In the root's loop over `source`, set `counts(source)` using the grid
   width `params%nx` and that source's `source_rows`. Set `displs(source)`
   using the number of global rows before `source_first`. Check your
   expressions against the table.
2. Add `MPI_Gatherv` to the `use mpi_f08, only:` list. Call it once on
   **every rank**, including rank zero, after the root's loop. Use the
   following argument order.

| Argument | What to supply |
|---|---|
| Send buffer | All columns of local rows 2 through `nrows + 1`. Exclude both ghosts. |
| Send count | Number of real values owned by this rank, including the cold side columns. |
| Send datatype | `MPI_DOUBLE_PRECISION` for this build. |
| Receive buffer | The entire `phi_global` array, including the cold boundary rows. |
| Receive counts | `counts`, one entry per rank. |
| Displacements | `displs`, measured from the beginning of `phi_global`. |
| Receive datatype | The same datatype as the sender. |
| Root and communicator | `root` and `MPI_COMM_WORLD`. |

The full-width section is contiguous. There is no need to pack a buffer.
Rank zero contributes its own strip from `phi` just like the other
ranks. If you place the collective inside the root-only branch, the program
can hang.

The supplied root-only call to [write_snapshot](../source-code/snapshot_io/README.md#write-a-snapshot)
uses the original time step and zero completed updates. Only rank zero
needs the output path. It broadcasts the write status so all processes
can finish consistently if the file cannot be written.

## Build and check

Follow the [MPI setup](building.md#building-and-launching-mpi-exercises).
Run these commands from the repository root. Both `--steps 0` and an
output path are required.

```sh
pixi run build ex38
pixi run mpi 4 ./build/debug/bin/ex38 --nx 9 --ny 13 --dt 0.0001 --steps 0 -o build/ex38.txt
pixi run solve --nx 9 --ny 13 --dt 0.0001 --steps 0 -o build/ex38-reference.txt
pixi run compare build/ex38-reference.txt build/ex38.txt
```

Before you complete the starter, the writer saves an all-zero field and
the comparison fails. After completing both tasks, expect `PASS`.
Repeat with one and two ranks using the same reference file. Does the
number of processes change the field?

For a more thorough check, run the [snapshot tests](../tests/check_gather.py)
on your executable.

```sh
pixi run python tests/check_gather.py 2 mpiexec -n 2 ./build/debug/bin/ex38
```

The first 2 is the expected process count. The second launches two
processes. The checker verifies the header, temperatures and boundaries
for several decompositions, including one owned row per rank. It also
checks missing and invalid output paths. Success is silent.

Compare your work with the [solution](../source-code/exercise-38/solution/main.f90).

**Discussion.** How much memory does rank zero need as the grid grows?
It holds both its local strip and the complete plate. Gathering is convenient
for reusing the existing writer, but that extra memory and the serial write
can limit scalability. A future time-stepping solver can gather only when
it needs a snapshot.
