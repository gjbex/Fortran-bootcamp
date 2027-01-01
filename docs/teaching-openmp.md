# Teaching OpenMP · Exercises 22–34

Use this guide alongside the [Fortran guide](teaching-fortran.md). Start with
the two-buffer subroutine from [exercise 21](exercise-21.md). Each heading
opens the participant notes. File links point to the code to edit, except
for the supplied calibration program in exercise 28.

The [standalone OpenMP directory](../source-code/teachers/openmp/)
includes the Exercise 21 solver and the Exercise 22 starter. Trace the
unchanged call to `advance` before adding the first directive.

Plan about 20 minutes of teaching and 20 minutes of practice per exercise.
Before students edit a directive, ask who reads each array, who writes it
and when another thread can safely use it. Use the **Check** questions to
test their reasoning. Leave the triangular tile investigation for extra time.

| Exercises | Question for the class |
|---|---|
| 22–24 | Which work belongs to the team, each thread or one thread? |
| 25–27 | How do threads and SIMD lanes combine partial results? |
| 28–30 | Is the limiting factor data movement or uneven work? |
| 31–33 | Which updates and phase boundaries need synchronisation? |
| 34 | What must a deferred task remember, and when must it finish? |

Use the [project build](building.md) with OpenMP enabled. Compare one thread
with several, set `OMP_NUM_THREADS` explicitly and use `OMP_DYNAMIC=false`
for controlled runs. Check results before timing. Use repeated optimised runs
with the same inputs and record the actual team size where available.
Published timings describe the tested system. Have learners predict which
effects might change on theirs.

## From loop parallelism to a persistent team

### [22 — Distribute the stencil rows](exercise-22.md)

[`heat_equation.f90`](../source-code/exercise-22/skeleton/heat_equation.f90)

- **Teach** the Fortran sentinel `!$omp`, continuation `!$omp&` and paired `parallel do` / `end parallel do`. Explain team creation, worksharing, `schedule(static)` and `default(none)`. Share the grids, bounds and weights. The outer row index is implicitly private. Mark the inner index private explicitly.
- **Check** Why can neighbours share input values? The old grid is read-only and each iteration writes a distinct output row. A correct serial run alone cannot show whether the compiler enabled OpenMP.

### [23 — Keep one team alive](exercise-23.md)

[`heat_equation.f90`](../source-code/exercise-23/skeleton/heat_equation.f90)

- **Teach** separate `parallel` and `do` constructs. Every thread runs the time loop with a private step counter. Distribute only the spatial loop. Use `single` for the edges and the three `move_alloc` calls on shared allocations.
- **Check** Why two waits per update? The implicit `end do` barrier completes all rows before one thread swaps. The `end single` barrier makes the swap visible before the next update. There is no entry barrier at `single`.

### [24 — Alternate buffers](exercise-24.md)

[`heat_equation.f90`](../source-code/exercise-24/skeleton/heat_equation.f90) · [`main.f90`](../source-code/exercise-24/skeleton/main.f90)

- **Teach** how all threads call a procedure containing a worksharing `do` within the current team. They must encounter the worksharing constructs in the same order. Use the parity of the completed count to choose the input. Preserve both buffers' cold edges with `intent(inout)`.
- **Check** Which buffer holds steps 0, 1 and 2 in the driver? `phi_old`, `phi`, then `phi_old`. Removing the swap eliminates its wait. Retain the loop barrier because the next stencil reads neighbouring rows.

## Reductions and vectorisation

### [25 — Decide together when to stop](exercise-25.md)

[`heat_equation.f90`](../source-code/exercise-25/skeleton/heat_equation.f90)

- **Teach** `reduction(max:max_change)` on a second worksharing loop. Each thread accumulates a private maximum. The original shared value also participates, so initialise it to zero and reset it each step. In `single`, divide by the time step and record the completed count.
- **Check** When can all threads test the exit condition? After the stencil barrier, the reduction barrier and the final `end single` barrier. All must see the same rate and make the same decision.

**Optional extension.** [Fortran 2023 reductions](exercise-25-concurrent.md)
revisit Exercise 12. Ask how many times the field would be scanned if
every thread in a persistent team encountered an ordinary Fortran loop.
Compare two scans called once per update, then use the
[compiler evidence](exercise-25-results.md) to discuss which loop each
compiler distributes and the cost of repeatedly starting parallel work.

### [26 — Fuse the reduction with the stencil](exercise-26.md)

[`heat_equation.f90`](../source-code/exercise-26/skeleton/heat_equation.f90)

- **Teach** how the shared accumulator reaches `advance_checked` through an `intent(inout)` dummy. Attach the maximum reduction to the row loop. Compare each newly computed point with its old value while both are available. Keep the fixed-step path separate.
- **Check** What disappears? The second traversal and one loop barrier. Unchanged edges contribute zero. Compare stopping step, rate and field with exercise 25.

### [27 — Vectorise the inner loop](exercise-27.md)

[`heat_equation.f90`](../source-code/exercise-27/skeleton/heat_equation.f90)

- **Teach** `!$omp simd` on the contiguous first index. Distinguish threads sharing rows from vector lanes sharing points within a row. In the checked kernel, add a SIMD maximum reduction inside the existing thread reduction.
- **Check** Where does a lane's maximum go? Into the thread's running maximum, then into the team's result. Inspect vectorisation reports for both versions because the compiler may already vectorise the original loop.

## Measurement, locality and load balance

### [28 — Estimate a Roofline](exercise-28.md)

[`calibrate.f90`](../source-code/exercise-28/calibrate.f90)

- **Teach** this as a measurement lab using the exercise 27 fixed-step solver and supplied [benchmark](../source-code/exercise-28/benchmark.py). Read `omp_get_wtime()`, `omp_get_num_threads()` and `do simd` in the calibration code. Distinguish the streaming copy from arithmetic on thread-private data.
- **Check** What limits the estimated rate? With 10 floating-point operations and 16 useful bytes per update, intensity is 0.625 operations per byte. Multiply measured bandwidth in GB/s by that intensity and take the smaller of this rate and the measured arithmetic rate in GFLOP/s. The useful byte count estimates traffic and can differ from actual memory transfers.

### [29 — Advance a tile through three steps](exercise-29.md)

[`heat_equation.f90`](../source-code/exercise-29/skeleton/heat_equation.f90)

- **Teach** the supplied `collapse(2) schedule(static)` over tile origins. Draw the owned output and overlapping input halos. Trace the local scratch arrays with explicit lower bounds. The supplied first update retains two halo layers. Students compute the second with one layer and the third over owned points only. Clip at physical boundaries.
- **Check** Why are overlapping halos safe? Threads share input reads and keep intermediate writes private. Final writes are disjoint. A three-step group flips buffer parity. Use ordinary updates for leftover steps and for per-step stopping tests.

### [30 — Query the runtime and schedule rows](exercise-30.md)

[`heat_equation.f90`](../source-code/exercise-30/skeleton/heat_equation.f90)

- **Demonstrate** the [missing import](exercise-30.md#catch-a-missing-import) in about three minutes. Save the example as `build/check_import.f90` and run `pixi run gfortran -std=f2018 -fopenmp -Wimplicit-interface -fsyntax-only build/check_import.f90` after each edit. Expect a warning with plain `implicit none`, an error with `implicit none (type, external)`, then a clean check after restoring the import. Use a subroutine because an undeclared function result already triggers a type error. Keep the extended form in programs and modules throughout the remaining OpenMP exercises.
- **Teach** `use omp_lib`, zero-based `omp_get_thread_num()` and actual team size from `omp_get_num_threads()` inside the region. Record the latter once in `single`. With `schedule(runtime)`, set `OMP_SCHEDULE` before starting the process. Compare contiguous `static`, cyclic `static,1`, on-demand `dynamic,1` and decreasing chunks with `guided,1`. `OMP_DYNAMIC` controls team sizing.
- **Check** Do three rows per thread mean equal work? On the 14 × 14 triangle with four threads, contiguous blocks give 3, 12, 21 and 30 updates. Cyclic assignment gives 12, 15, 18 and 21. Both total 66. Compare with the square before attributing a timing change to imbalance.

## Shared updates and synchronisation

### [31 — Diagnose a lost increment](exercise-31.md)

[`main.f90`](../source-code/exercise-31/skeleton/main.f90)

- **Teach** the read, modify and write behind a shared `integer(int64)` increment. Use the deliberate `--method race` only to demonstrate the hazard. Compare `atomic update` on one increment, a named `critical` region around it and `reduction(+:above)` with private counts. Remove the reduction variable from `shared` on the combined construct.
- **Check** Does a correct count on one run clear the race? No. Validate each safe method against the serial count of all points strictly above the threshold. Discuss how often threads contend as the threshold changes.

### [32 — Reduce a mean and a histogram](exercise-32.md)

[`main.f90`](../source-code/exercise-32/skeleton/main.f90)

- **Teach** `reduction(+:total,histogram)` for a scalar and an array. Each private histogram has a counter per bin. Explain floating-point rounding when partial sums are regrouped. For a fixed summation order, compute each row's sum serially within its assigned thread, then add row sums in row order after the region.
- **Check** What must agree across schedules? Integer bin counts agree if they fit in the counters. The ordinary mean can differ in low bits. The supplied `transfer` exposes the bit pattern. Reproducibility under the same build does not establish accuracy.

### [33 — Place a barrier at the dependency](exercise-33.md)

[`main.f90`](../source-code/exercise-33/skeleton/main.f90)

- **Teach** Fortran's `!$omp end do nowait` on both independent loops computing conductivity and volumetric heat capacity from temperature. Place one explicit `!$omp barrier` where all threads encounter it before the cyclic loop that divides the fields.
- **Check** Why keep the consumer's final wait? The next pass could overwrite data still being read. The second producer's usual end barrier could also provide the required wait if only the first loop used `nowait`.

## Explicit tasks

### [34 — Create one task per tile](exercise-34.md)

[`heat_equation.f90`](../source-code/exercise-34/skeleton/heat_equation.f90)

- **Teach** how the supplied `single` gives one thread the job of generating tasks. Any team thread may execute a task immediately or later. Use `task default(none)`, `firstprivate(x,y,rx,ry)` for tile origins and weights, `shared(phi_old,phi)` for the grids and `end task` after the tile call.
- **Check** Where does `taskwait` belong? Once after both tile loops, before the next group reuses the buffers. It waits for the generating task's direct children. Waiting per tile would inhibit overlap. The supplied `end single copyprivate(completed)` broadcasts the completed count for the remaining steps.

### Optional extension · [Triangular plate](exercise-34-triangle.md)

Revisit the varying row lengths from exercise 30. Dense enumeration includes
empty tiles. Active enumeration skips them but still includes partially filled
tiles. Keep the diagonal cold at every intermediate update. Compare `static`,
`static,1`, `dynamic,1` and explicit tasks for each enumeration, holding the
grid and tile size fixed. Ask why skipping empty entries can change cyclic
ownership even though the number of updated points stays the same. Use the
[measured results](exercise-34-triangle-results.md) after predictions.

## Optional independent study after Exercise 34

Allow 2–3 hours outside class for [Where is the heater?](openmp-capstone.md).
Ask learners to sketch which threads own each grid and each score before
they write directives. Introduce nested teams with `OMP_MAX_ACTIVE_LEVELS`
and a list in `OMP_NUM_THREADS`. Have them verify the actual team sizes
and explain why a fixed budget matters. Assess the full prediction table,
the gap between the two best fits and the evidence for their scheduling
choice. Save the [worked example and timings](openmp-capstone-results.md)
for the debrief.

Allow another 60–90 minutes for [early termination](openmp-pruning.md).
Ask why a stale valid bound can waste work safely while publishing a partial
score can discard the true winner. Have participants predict the work
with a fixed bound before switching to a shared minimum. Use the
[timings and interval counts](openmp-pruning-results.md) to discuss whether
tasks actually beat dynamic loop scheduling. A valid plot leaves unfinished
scores blank even when the winner is known.
