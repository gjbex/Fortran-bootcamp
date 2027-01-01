# Fortran Bootcamp

Build a solver for heat diffusion in a square plate over five days.
Start with a temperature field, advance it through time and check it
against Python. Then explore how the same calculation runs on multiple
threads and across MPI processes.

## Get started

1. [Set up the build environment](building.md#first-build) and run the tests.
2. [Explore the heat equation](heat-equation.md) and run the Python reference.
3. [Initialise the plate](exercise-01.md) in your first Fortran program.

## Exercises

| Part | Start here | What you will build |
|---|---|---|
| Modern Fortran · 1–21 | [Initial state](exercise-01.md) | A configurable solver with diagnostics and restart files |
| OpenMP · 22–34 | [Parallel stencil](exercise-22.md) | A shared-memory solver with reductions, vectorisation and tile tasks |
| MPI · 35–38 | [Processes and ranks](exercise-35.md) | A distributed initial field and a snapshot assembled on rank zero |

Work through the starter code before opening the solution. For performance
experiments, record your own timings before consulting the sample results.
The [loop-order benchmark](exercise-10-results.md) illustrates how to
interpret timing variation.

## Optional independent study

After Exercise 21, explore [spatial blocking](modern-fortran-capstone.md)
on one CPU core. Allow 60–90 minutes outside the teaching schedule.
You can go straight from Exercise 21 to either parallel programming track.

After Exercise 34, try [Where is the heater?](openmp-capstone.md).
Allow 2–3 hours to solve an inverse problem and compare OpenMP strategies
for running many simulations. The two capstones are independent.
An optional [second stage](openmp-pruning.md) adds early termination and
compares five ways to schedule the remaining work.

## For instructors

Use the [modern Fortran guide](teaching-fortran.md) and the
[OpenMP guide](teaching-openmp.md) to plan short introductions and check
understanding before each hands-on exercise.

Copy the [OpenMP](../source-code/teachers/openmp/) or
[MPI](../source-code/teachers/mpi/) teaching directory to prepare a
demonstration. Both include the [Exercise 21 serial solver](exercise-21.md),
all its Fortran modules, the first starter and a standalone CMake build.
The MPI track can be taught independently of OpenMP.
