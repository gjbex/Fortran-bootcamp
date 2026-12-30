# Exercise 36 — Broadcast the simulation parameters

**20 minutes of teaching and 20 minutes of practice.** Read the heat
equation options once on rank zero. Give every process the same grid
dimensions, time step and number of updates using `MPI_Bcast`.
We will divide the plate among these processes in the next exercise.

## Predict the starter's output

In [Exercise 35](exercise-35.md) every process ran the same program in
its own address space. Here each process has its own instance of
[simulation_parameters](../source-code/exercise-09/solution/simulation_config.f90).
Only rank zero calls `read_options`. What values will the other ranks print?

Follow the [MPI setup](building.md#building-and-launching-mpi-exercises),
then build and run the [starter](../source-code/exercise-36/skeleton/main.f90).

```sh
pixi run build ex36
pixi run mpi 2 ./build/debug/bin/ex36 --nx 33 --ny 25 --dt 0.0001 --steps 100
```

Rank zero prints the requested values. Rank one still has the type's
defaults, including `steps=-1`. A one-process test would miss this bug.

## How a broadcast works

A broadcast copies a value from a designated **root** to every other
process in a communicator. All members, including the root, call the
same collective. Look at the first broadcast, supplied in the starter.

```fortran
call MPI_Bcast(status, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
```

| Argument | Meaning here |
|---|---|
| `status` | Local buffer. The root supplies the value and the other ranks receive it. |
| `1` | Number of elements in the buffer. This is one scalar, regardless of the number of processes. |
| `MPI_INTEGER` | MPI datatype matching a default Fortran integer. |
| `root` | Rank of the source process, set to zero in this program. |
| `MPI_COMM_WORLD` | Communicator containing all processes in the job. |

When the blocking call returns, the calling process can use its local
value. Do you know that every other rank has returned too? No. A broadcast
does not guarantee that all processes have reached the same point.

## Why broadcast the status first?

The [shared parser](../source-code/command_line/README.md#returning-a-status-to-mpi-callers)
prints help or an error on rank zero and returns a status. If rank zero
stopped immediately, the other processes could wait indefinitely for data.

* On `options_ok`, every process participates in the parameter broadcasts.
* On `options_help`, all processes skip them and finalise MPI successfully.
* On `options_error`, all processes skip them, finalise MPI and exit with an error.

The variable `status` describes command-line parsing. It is the data being
broadcast, separate from MPI's optional error argument.

## Your task

Inside the supplied `if (status == options_ok)` block, add one broadcast
per component in the following order. Keep the parser call on rank zero
and the four broadcasts outside the rank-zero condition.

| Local buffer | Fortran declaration | MPI datatype for this build |
|---|---|---|
| `params%nx` | `integer` | `MPI_INTEGER` |
| `params%ny` | `integer` | `MPI_INTEGER` |
| `params%dt` | `real(real64)` | `MPI_DOUBLE_PRECISION` |
| `params%steps` | `integer` | `MPI_INTEGER` |

The bootcamp compiler uses 64-bit double precision. Check that assumption
when changing compiler settings. The derived type mixes integers and a
real, so treating it as four consecutive integers would be incorrect.

Use the same communicator, root and call order on every rank. Reversing
the two dimension broadcasts on only one rank can silently interchange
its grid dimensions because both messages have the same datatype.

## Build and check

```sh
pixi run build ex36
pixi run mpi 4 ./build/debug/bin/ex36 --nx 33 --ny 25 --dt 0.0001 --steps 100
```

Expect one line per rank in any order. For example, rank two should print

```text
Rank 2 nx=33 ny=25 dt= 1.0000000000000000E-004 steps=100
```

Repeat with zero steps, then try help and an unstable time step.

```sh
pixi run mpi 2 ./build/debug/bin/ex36 --nx 7 --ny 11 --dt 0.001 --steps 0
pixi run mpi 2 ./build/debug/bin/ex36 --help
pixi run mpi 2 ./build/debug/bin/ex36 --nx 33 --ny 25 --dt 0.1 --steps 1
```

Help should print once. The last command should fail with one parser
diagnostic. Neither command should print rank reports or hang.

To check your executable automatically, run

```sh
pixi run python tests/check_broadcast.py 2 mpiexec -n 2 ./build/debug/bin/ex36
```

The first 2 is the expected process count. The second launches two
processes. The checker is silent on success. Compare with the
[solution](../source-code/exercise-36/solution/main.f90) afterwards.

**Discussion.** Should rank zero also broadcast the grid spacings and
stencil weights? Each process can compute them from the four parameters
using the type-bound functions from [Exercise 9](exercise-09.md).
