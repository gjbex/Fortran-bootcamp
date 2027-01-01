# Exercise 35 — Meet the MPI processes

**20 minutes of teaching and 20 minutes of practice.** Launch one Fortran
program several times in a single MPI job. Have each process report its
identity. By the end you should be able to explain why four processes can
report the same processor name and four different ranks.

Teachers can find the [Exercise 21 serial solver](exercise-21.md), this starter and a
working example of distributed initialisation in the
[standalone MPI directory](../source-code/teachers/mpi/).

## From one process to many

The serial solver uses two temperature arrays, `phi_old` and `phi`.
With the Message Passing Interface (MPI), each process has its own
address space. This track requires no OpenMP experience.
If four processes each allocate the whole plate, you have four copies.
Later exercises will divide the plate among processes and exchange the
temperatures needed at the edges of each piece.

All processes run the same program and can take different actions depending
on their data or identity. This is called **single program, multiple data**
(SPMD). There is no loop in the program that creates the other processes.
The launcher starts them.

A **communicator** identifies a group of processes and a communication
context. In this exercise `MPI_COMM_WORLD` includes all processes launched
together. Each has a unique **rank** within that communicator. For four
processes the ranks are 0, 1, 2 and 3. Fortran arrays can still start at 1.
Rank zero is an ordinary process. We can choose to give it extra work later.

## Try the starter

Follow the [MPI setup instructions](building.md#building-and-launching-mpi-exercises)
once. From the repository root, build and run the [starter](../source-code/exercise-35/skeleton/main.f90).

```sh
pixi run build ex35
pixi run mpi 2 ./build/debug/bin/ex35
```

Both processes print `Rank -1 of 0 on unknown`. Each has its own copy of
the same placeholder variables. Predict how many lines you will get if
you change the process count to three.

## Your task

Recall the [missing import in Exercise 30](exercise-30.md#catch-a-missing-import).
The starter keeps `implicit none (type, external)`. Importing `mpi_f08`
provides explicit interfaces for the MPI subroutines, so a misspelled
call such as `call MPI_Innit()` is diagnosed during compilation.

Use `call` for each routine in the supplied `mpi_f08` module. It provides
explicit Fortran interfaces and makes the final integer error argument
optional. For this exercise leave MPI's default error handling in place.

| Routine | Arguments in order | Purpose |
|---|---|---|
| `MPI_Init` | None | Initialise MPI once per process before making the queries. |
| `MPI_Comm_rank` | `MPI_COMM_WORLD`, `rank` | Get this process's rank. |
| `MPI_Comm_size` | `MPI_COMM_WORLD`, `nprocs` | Get the number of processes in the communicator. |
| `MPI_Get_processor_name` | `processor`, `name_length` | Get the processor name and the number of characters used. |
| `MPI_Finalize` | None | Finish MPI on every process after printing. |

Replace the placeholder assignments. Keep the supplied output statement.
The character buffer is sized using `MPI_MAX_PROCESSOR_NAME` and
`processor(:name_length)` selects the meaningful part. A processor name
often identifies a host. It cannot tell you which CPU core ran the process.

## Build and check

```sh
pixi run build ex35
pixi run mpi 1 ./build/debug/bin/ex35
pixi run mpi 2 ./build/debug/bin/ex35
pixi run mpi 4 ./build/debug/bin/ex35
```

The Pixi task expands to `mpiexec -n` followed by your arguments.
One possible four-process run is

```text
Rank 2 of 4 on laptop
Rank 0 of 4 on laptop
Rank 3 of 4 on laptop
Rank 1 of 4 on laptop
```

Check that every rank appears exactly once, all processes agree on the
size, and each name is nonempty. Repeat the run. The launcher collects
output from independent processes, so the order can vary. Seeing the same
order every time gives no guarantee that the next run will follow it.

To check **your own executable** automatically with two processes, run

```sh
pixi run python tests/check_ranks.py 2 mpiexec -n 2 ./build/debug/bin/ex35
```

The first 2 is the expected size and the second is the launch count.
The checker is silent on success. Compare with the
[solution](../source-code/exercise-35/solution/main.f90) when you are ready.

## Predict and test

Temporarily put only the print statement inside `if (rank == 0) then`
and `end if`. Rebuild and launch four processes. How many lines appear?
What size does rank zero report? Explain why every process still needs to
initialise and finalise MPI. Restore the original print statement afterwards.
