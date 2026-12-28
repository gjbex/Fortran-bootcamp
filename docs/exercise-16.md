# Exercise 16 — One snapshot interface for two precisions

**20 minutes of teaching and 20 minutes of practice.** Extend
`snapshot_io` so that callers can pass either a single-precision or a
double-precision field to `read_snapshot` and `write_snapshot`. Check
both in one program, without running the solver.

In [Exercise 15](exercise-15.md), the single-precision solver converted
the entire grid to double precision when saving it. With a generic
interface the same call works for either working precision.

```fortran
call write_snapshot(output, temperature, params%dt, completed_steps)
```

## How does the compiler choose?

A *generic name* groups several *specific procedures*. You have already
used generic intrinsics such as `abs`. For a module of your own, place
an interface block in the specification part, before `contains`.

```fortran
interface write_snapshot
    module procedure write_snapshot_32, write_snapshot_64
end interface write_snapshot
```

For these calls the compiler can distinguish procedures by the type,
kind or rank of a required argument. Here both fields are real arrays of
rank two. Only the **kind of the field** differs. The compiler knows
that kind even when an allocatable field has yet to be allocated.
The filename, grid dimensions and numbers in the file play no role in
selecting the reader.

| Argument | Reader | Writer |
|---|---|---|
| `filename` | Character input | Character input |
| `field` | Allocatable rank-two real output, either kind | Rank-two real input, either kind |
| `dt` | Double-precision output | Double-precision input |
| `steps` | Integer output | Integer input |
| `message` | Optional allocatable character output | Same |

Keep the specific procedures private. This lets users of the module
depend on just two names. Each specific procedure forwards its field
to the supplied [record routines](../source-code/snapshot_io/snapshot_records.f90)
using either the `field32` or the `field64` keyword. The record routines
handle validation, file operations and error reporting for both kinds.

## Your task

1. Edit [snapshot_io.f90](../source-code/exercise-16/skeleton/snapshot_io.f90).
   Use the supplied double-precision procedures as models for
   `read_snapshot_32` and `write_snapshot_32`. Change the field kind
   and the forwarding keyword. Keep `dt` in double precision and forward
   the optional `message` in both procedures.
2. Add the interface above and a corresponding reader interface.
   The starter will fail to compile until the public names are defined.
3. In [main.f90](../source-code/exercise-16/skeleton/main.f90), declare
   `single_field`. Read the original input a second time into this array
   and write it to `output32`. Use the same two public names as for
   `double_field`. No `real(...)` conversion or precision switch is needed.
4. Predict what would happen if you changed `dt` to `real(real32)` in
   the main program. Which specific procedure would still match?

## Build and check

From the repository root, create a rectangular reference field and
write it back through each pair of specific procedures. Use three
distinct paths. The writer replaces existing output files.

```sh
pixi run build ex16
mkdir -p build/ex16
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 100 -o build/ex16/input.txt
./build/debug/bin/ex16 build/ex16/input.txt build/ex16/double.txt build/ex16/single.txt
pixi run compare build/ex16/input.txt build/ex16/double.txt
pixi run compare build/ex16/input.txt build/ex16/single.txt --atol 1e-7 --rtol 0
pixi run python tests/check_generic_io.py ./build/debug/bin/ex16
```

On the tested build, the double-precision round trip reproduced the
reference exactly. The largest absolute difference for single precision
was about `2.98e-8`. These differences come from storing the input in
single precision. No time steps were taken. The Python check verifies
the header and every value against the expected rounding. It catches
a program that accidentally writes the double-precision field twice.

Neither procedure matches a single-precision `dt`. Both require
`real(real64)` for that argument. This is a useful compile-time check
that the metadata retains its precision.

Compare your [module](../source-code/exercise-16/solution/snapshot_io.f90)
and [program](../source-code/exercise-16/solution/main.f90) with the
solution. The shared library uses this solution module. Your starter
builds its own copy in a separate module directory, so an unfinished
interface cannot affect earlier exercises.

```sh
pixi run build ex16_solution
pixi run test -R 'ex16|snapshot_io'
```

## What changed in memory and on disk?

The writer passes rows directly to formatted output in the field's own
kind. The reader parses one row at a time in double precision and checks
its range before converting to single precision. A temperature larger
in magnitude than the largest finite single-precision number produces
a diagnostic. Small values may still round to zero.

Both writers use the same text format. A single-precision field needs
half the array storage, but the file uses the same number of characters
per value. The generic interface makes it possible to avoid a full-grid
temporary. The implementation of the specific procedures determines
whether that saving is realised.

Continue with [Exercise 17 — Checkpoint and restart a simulation](exercise-17.md).
