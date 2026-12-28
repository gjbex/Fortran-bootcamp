# Exercise 4 — Advance the plate through time

**Goal** — Repeat the update from [Exercise 3](exercise-03.md) and
exchange the roles of two arrays after every step. Be able to identify
the latest field after any number of steps, including zero. Allow about
20 minutes for the introduction and 20 minutes for implementation and checks.

## Why swap the arrays?

At the start of each step, `temperature` holds the current field. The
[five-point stencil](exercise-02.md#which-values-do-you-need) reads it
and writes the interior of `next_temperature`. Every point needs neighbours
from the same instant, so finish **both spatial loops** before swapping.

Suppose we simply repeated the loops twice without changing either
array's role. What would the second pass read? Which time would its
result represent?

Call the two blocks of storage A and B. Initially A contains the initial
field and B is zero. Trace the first two updates.

| Moment | `temperature` | `next_temperature` |
|---|---|---|
| Before the loop | A, initial state | B, ready for output |
| After update 1, before swap | A, initial state | B, step 1 |
| After swap 1 | B, step 1 | A, initial state |
| After update 2, before swap | B, step 1 | A, step 2 |
| After swap 2 | A, step 2 | B, step 1 |

The latest field alternates between A and B. After each swap its Fortran
name is always `temperature`. Both arrays start with zero edges and the
stencil overwrites every interior point, so neither needs clearing inside
the time loop.

## What you need from Fortran

- **Allocatable arrays.** The starter declares `temperature` and
  `next_temperature` with `allocatable` and deferred dimensions `(:, :)`.
  The `allocate` statement gives them storage and shape. Allocation alone
  does not initialise the temperatures.
- **Moving an allocation.** After `call move_alloc(source, destination)`,
  `destination` owns the storage previously held by `source`, and
  `source` is unallocated. If `destination` already owns storage, that
  storage is released first. Preserve any allocation you still need.
- **An outer counted loop.** A loop from 1 through `steps` with the
  default increment executes zero times when `steps` is zero.

An assignment such as `temperature = next_temperature` would also make
the new values available for the next step. It copies the entire grid
each time. Exchanging allocations avoids that extra memory traffic.

## Complete the starter

Open [skeleton/main.f90](../source-code/exercise-04/skeleton/main.f90). The supplied
`read_step_count()` reads an optional non-negative integer from the command
line and defaults to 100. Leave it and the initialisation procedure unchanged.
The unfinished program still performs and reports just one step.

1. Declare an integer loop counter and a third allocatable array called
   `temporary` with the same type and rank as `temperature`. Leave it
   unallocated. Only two grids need storage.
2. Wrap the existing pair of spatial loops in a time loop. Keep the
   initialisation before the time loop and the output call after it.
3. At the end of each iteration, use three calls to `move_alloc`.
   First move the old field to `temporary`. Decide which two moves
   complete the swap and leave `temporary` unallocated again.
4. Change the output call to save the latest field to `final.txt` and
   record the number of completed steps. Use the requested count
   `steps` in the header. After normal completion the loop counter has
   already advanced past the last iteration.

## Build and check

After the [first build](building.md#first-build), run these commands from
the repository root in Bash. Start with two steps, the first case that
depends on the preceding update.

```sh
mkdir -p build/ex04
pixi run build ex04 && (cd build/ex04 && ../debug/bin/ex04 2)
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 2 -o build/ex04/expected.txt
pixi run compare build/ex04/expected.txt build/ex04/final.txt
```

Expect **PASS**. If the comparison reports different final times, check
the header first. If the times agree but the values differ, trace which
allocation each array owns immediately before the second update.

Now check the initial state, an odd count and an even count. Each run
replaces the preceding snapshot, so compare before starting the next run.

```sh
for steps in 0 1 99 100; do
    (cd build/ex04 && ../debug/bin/ex04 "$steps") || break
    pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps "$steps" -o build/ex04/expected.txt || break
    pixi run compare build/ex04/expected.txt build/ex04/final.txt || break
done
pixi run visualize build/ex04/final.txt -o build/ex04/final.png
```

After 100 steps the time should be 0.01 and the maximum temperature
about 0.870352. Compare the plot with the initial state from Exercise 1.

## Check your reasoning

Without a swap or a copy, each pass reads the initial field and computes
step 1 again. With the swap, saving `next_temperature` after the loop
would give the previous step, or the zero-filled workspace for zero steps.

Compare your implementation with the [complete solution](../source-code/exercise-04/solution/main.f90).
Run `pixi run test -R ex04` to check the supplied solution against Python
for all five step counts.

Continue with [Exercise 5 — Return one time step from a function](exercise-05.md).
