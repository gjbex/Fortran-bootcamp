# Fortran Bootcamp

Build a solver for heat diffusion in a square plate over five days.
Start with a temperature field, advance it through time and check it
against Python. Then explore how the same calculation runs on multiple
threads with OpenMP. The instructor supplies the MPI material separately.

## Get started

1. [Get the bootcamp files](building.md#get-the-bootcamp-files) using Git or a ZIP download.
2. [Install Pixi](building.md#install-pixi) and check that your terminal can find it.
3. [Set up the build environment](building.md#first-build) and run the tests.
4. [Explore the heat equation](heat-equation.md) and run the Python reference.
5. [Initialise the plate](exercise-01.md) in your first Fortran program.

## Exercises

| Part | Start here | What you will build |
|---|---|---|
| Modern Fortran · 1–21 | [Initial state](exercise-01.md) | A configurable solver with diagnostics and restart files |
| OpenMP · 22–34 | [Parallel stencil](exercise-22.md) | A shared-memory solver with reductions, vectorisation and tile tasks |

Work through the starter code before opening the solution. For performance
experiments, record your own timings before consulting the sample results.
The [loop-order benchmark](exercise-10-results.md) illustrates how to
interpret timing variation.

## Optional independent study

After Exercise 21, explore [spatial blocking](modern-fortran-capstone.md)
on one CPU core. Allow 60–90 minutes outside the teaching schedule.
You can go straight from Exercise 21 to Exercise 22.

After Exercise 34, try [Where is the heater?](openmp-capstone.md).
Allow 2–3 hours to solve an inverse problem and compare OpenMP strategies
for running many simulations. The two capstones are independent.
An optional [second stage](openmp-pruning.md) adds early termination and
compares five ways to schedule the remaining work.

## For instructors

Use the [modern Fortran guide](teaching-fortran.md) and the
[OpenMP guide](teaching-openmp.md) to plan short introductions and check
understanding before each hands-on exercise.

Copy the [OpenMP teaching directory](../source-code/teachers/openmp/)
to prepare a demonstration. It includes the [Exercise 21 serial solver](exercise-21.md),
all its Fortran modules, the Exercise 22 starter and a standalone CMake build.
