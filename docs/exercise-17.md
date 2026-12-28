# Exercise 17 — Checkpoint and restart a simulation

**20 minutes of teaching and 20 minutes of practice.** Save the state
periodically using the [generic text I/O from Exercise 16](exercise-16.md).
Resume from a saved state and check the result against an uninterrupted run.

Suppose a job ends after update 55 and you save every 20 updates.
What is the latest state you can recover? How many updates must the
restarted job perform to reach step 100?

## What belongs in a checkpoint?

The [snapshot format](heat-equation.md#write-the-same-file-from-fortran)
already stores everything this explicit solver needs to continue.

| Saved state | How to use it on restart |
|---|---|
| Current temperature field | Use it as the input to the next stencil update. |
| Grid dimensions | Recover them from the allocated field with `size`. |
| Time step | Recompute the stencil weights with the restored grid dimensions. |
| Completed updates | Resume counting from this value and recover simulated time. |

There is no need to store the second grid. The
[advance function](../source-code/exercise-15/solution/heat_equation.f90)
defines every element of the next field, including the boundaries.
The target step, output paths, checkpoint interval and optional tolerance
are choices for the new run. They are supplied again on the command line.

**`--steps` is the total target.** At step 55 the latest periodic file
holds step 40. Reaching step 100 takes 60 more updates, including 15
that were computed before the interruption.

## Your task

Edit [skeleton/main.f90](../source-code/exercise-17/skeleton/main.f90).
The starter runs a fresh simulation. It skips periodic writes and stops
with a diagnostic if you request a restart. The supplied
[command-line module](../source-code/command_line/README.md) handles
the new options.

1. In the restart branch, replace the placeholder `error stop` with
   a call to `read_snapshot`. Pass `checkpoint%restart`, `temperature`,
   `params%dt` and `completed_steps`. The reader allocates the field.
   `completed_steps` includes the saved updates. Keep `params%steps`
   as the requested total.
2. Recover `params%nx` and `params%ny` from dimensions 1 and 2 of
   `temperature`. Reject a target below the saved count with
   `error stop '--steps is below the saved step count'`. An equal
   target is valid and needs no updates.
3. After the array swap and counter increment, check whether
   `checkpoint%interval` is positive. Inside that branch, use
   `mod(completed_steps, checkpoint%interval)` to find scheduled writes.
   A zero remainder means the interval divides the completed count.
4. Write the new field to `checkpoint%filename` with its time step and
   completed count. Do this before the convergence exit so an update
   that meets both conditions is saved.

Use nested `if` statements. The interval defaults to zero when saving
is disabled. Fortran can evaluate both operands of `.and.`, so a single
compound condition could evaluate `mod` with a zero divisor.

## Build and check

Run from the repository root. Start with an uninterrupted reference.

```sh
pixi run build ex17
mkdir -p build/ex17
solver=./build/debug/bin/ex17
opts="--nx 33 --ny 25 --dt 0.0001"
$solver $opts --steps 100 -o build/ex17/full.txt
```

Simulate an interruption by ending the first job early. Inspect the
checkpoint header before restarting.

```sh
$solver $opts --steps 55 --checkpoint-interval 20 --checkpoint build/ex17/state.txt
head -n 1 build/ex17/state.txt
$solver --restart build/ex17/state.txt --steps 100 -o build/ex17/resumed.txt
pixi run compare build/ex17/full.txt build/ex17/resumed.txt --atol 0 --rtol 0
```

The header should end in 40. Both final files should represent step 100
at simulated time 0.01. With the same executable, the text format retains
enough digits to recover each stored temperature exactly. A change of
precision, compiler or arithmetic order can affect this comparison.

Test your work in both precisions. The checks include a custom field
that cannot be reproduced by simply rerunning the initialisation.

```sh
pixi run build ex17_single
pixi run python tests/check_checkpoint.py ./build/debug/bin/ex17
pixi run python tests/check_checkpoint.py ./build/debug/bin/ex17_single
```

Compare with [solution/main.f90](../source-code/exercise-17/solution/main.f90).
Run `pixi run test -R ex17` to test `ex17_solution` and
`ex17_solution_single`.

## Restart rules

* Use either `--nx`, `--ny` and `--dt` together or `--restart FILE`.
  Only restart from a complete, compatible snapshot. The text header
  does not record the working precision or the model that produced it.
* Supply `--checkpoint FILE` and `--checkpoint-interval K` together,
  where `K` is a positive integer. The schedule uses the global step
  count. Restarting at 40 with interval 33 saves next at 66.
  There is no write at step zero or immediately upon loading a file.
* The optional `-o FILE` saves the final state even between checkpoints.
  Use a separate path. A short job that reaches no scheduled update
  leaves any old checkpoint untouched.
* If you supply `--tolerance`, the solver checks the rate after each
  new update. The checkpoint contains no previous field or stop reason,
  so it cannot tell whether the previous job had already converged.

## Optional extension — Keep the previous checkpoint

The writer replaces its destination directly. An interruption during
a write can leave the only checkpoint incomplete. Try alternating
between two paths. Inside the scheduled write branch, replace the
single write with the following code.

```fortran
if (mod(completed_steps / checkpoint%interval, 2) == 1) then
    call write_snapshot(checkpoint%filename // '.a', temperature, params%dt, completed_steps)
else
    call write_snapshot(checkpoint%filename // '.b', temperature, params%dt, completed_steps)
end if
```

With a fixed interval of 20 and a target of 65, expect step 60 in
`.a` and 40 in `.b`. Restart from each in turn and compare the results
at step 100. If the newest file is incomplete, the older one provides
a fallback. This scheme still requires you to select a valid file and
does not guarantee durability after a storage failure.

How would the cost of each write and the expected amount of repeated
work influence your choice of checkpoint interval?

Continue with [Exercise 18 — Binary checkpoints with unformatted stream I/O](exercise-18.md).
