# Exercise 18 — Binary checkpoints with unformatted stream I/O

**20 minutes of teaching and 20 minutes of practice.** Keep the restart
logic from [Exercise 17](exercise-17.md). Change how the program stores
its periodic checkpoints, verify an exact restart and compare read and
write performance with the text implementation.

## Two uses for the same field

* `--checkpoint` and `--restart` use a binary file for a solver that
  knows the layout and working precision.
* `-o` still writes an ordinary text snapshot for Python, visualisation
  and comparisons. A filename extension alone never changes the solver's
  choice of format.

Fortran separates two decisions. **Form** determines how values are
represented. Formatted I/O converts numbers to and from characters.
Unformatted I/O transfers their processor-dependent representations.
**Access** determines how the file is organised. Sequential unformatted
I/O uses records that may carry hidden record markers. With unformatted
stream access, two successive writes place the second sequence of
values immediately after the first.

```fortran
open(newunit=unit, file=filename, status='replace', action='write', &
     access='stream', form='unformatted', iostat=status, iomsg=detail)
```

Check `status` after opening the file and after each transfer.
Unformatted `read` and `write` statements omit the format specifier.
A whole-array transfer visits elements in Fortran array order, so the
first index varies fastest.

## Version 1 file layout

The following offsets count bytes from zero on the bootcamp system.
The file uses native byte order, eight-bit file storage units and
IEEE binary32 or binary64 fields. Write the individual header values
in this order, without padding.

| Offset | Value | Fortran representation |
|---:|---|---|
| 0 | Signature `HEAT2DCK` | `character(8)` |
| 8 | Version 1 | `integer(int32)` |
| 12 | Bits per temperature, 32 or 64 | `integer(int32)` |
| 16 | Number of x points, including edges | `integer(int32)` |
| 20 | Number of y points, including edges | `integer(int32)` |
| 24 | Time step | `real(real64)` |
| 32 | Completed updates | `integer(int32)` |
| 36 | Complete temperature array | `real(real32)` or `real(real64)` |

For a 33 × 25 grid, predict the length of each file by adding 36 bytes
to the number of points times the bytes per element. The reader uses
`inquire` to check the length before allocating memory. Fortran's
stream position `pos` starts at one, so after reading this header the
next position is 37.

## Your task

1. Edit [skeleton/checkpoint_io.f90](../source-code/exercise-18/skeleton/checkpoint_io.f90).
   Find the TODOs in `start_write` and `start_read`. Select unformatted
   stream access in both `open` statements. Keep `status='old'` when
   reading and `status='replace'` when writing.
2. Replace the two header placeholders with one `write` and one `read`.
   Use `int(value, int32)` for default integers in the output list.
   The reader already declares the matching variables. Use
   `iostat=status, iomsg=detail` on every transfer so the supplied
   error handling works.
3. In both precisions, replace the remaining placeholders with whole-array
   transfers of `field` in `read_checkpoint_32`, `read_checkpoint_64`,
   `write_checkpoint_32` and `write_checkpoint_64`. The generic interfaces,
   allocation, validation and closing logic are supplied. No explicit
   element loop is needed.
4. In [skeleton/main.f90](../source-code/exercise-18/skeleton/main.f90),
   switch the restart and periodic save calls to `read_checkpoint` and
   `write_checkpoint`. Remove the unused `read_snapshot` import.
   Keep the final `write_snapshot` call.

## Build and check

Run from the repository root. Until you finish the TODOs the starter
still produces text checkpoints. Use the uninterrupted Exercise 17
solution as a reference.

```sh
pixi run build ex17_solution ex18 ex18_single
mkdir -p build/ex18
opts="--nx 33 --ny 25 --dt 0.0001"
./build/debug/bin/ex17_solution $opts --steps 100 -o build/ex18/full.txt
./build/debug/bin/ex18 $opts --steps 55 --checkpoint-interval 20 --checkpoint build/ex18/state.bin
wc -c build/ex18/state.bin
./build/debug/bin/ex18 --restart build/ex18/state.bin --steps 100 -o build/ex18/resumed.txt
pixi run compare build/ex18/full.txt build/ex18/resumed.txt --atol 0 --rtol 0
pixi run python tests/check_binary_checkpoint.py ./build/debug/bin/ex18 ./build/debug/bin/ex18_single
```

The checkpoint holds step 40. Expect 6,636 bytes in double precision
and 3,336 in single precision. The resumed field should match exactly.
Try opening the double checkpoint with `ex18_single`. Why is a mismatch
more serious here than in a text file?

Compare your [module](../source-code/exercise-18/solution/checkpoint_io.f90)
and [program](../source-code/exercise-18/solution/main.f90) with the
solution. Run `pixi run test -R ex18` for the supplied checks.

## Compare performance

Build the release timers for your implementations. The
[driver](../source-code/exercise-18/benchmark.py) runs the same
[Fortran timer](../source-code/exercise-18/benchmark.f90) for each format.
It writes one field, immediately reads it back and verifies exact recovery.
Allow space for about 27 MB of temporary files in the working directory.

```sh
pixi run cmake --preset release
pixi run cmake --build --preset release --target ex18_timer ex18_single_timer
pixi run python source-code/exercise-18/benchmark.py
```

To time the supplied implementations, use

```sh
pixi run cmake --build --preset release --target ex18_solution_timer ex18_solution_single_timer
pixi run python source-code/exercise-18/benchmark.py --solution
```

For each precision, compare median times on the same grid. Divide
the text time by the binary time to obtain the speedup. Which format
benefits more from halving the field element size? Compare file sizes
as well as times. Throughput uses the actual bytes of each file, so a
larger file can show higher throughput even if the operation takes longer.

The operating system can serve an immediate read from memory and defer
writes after close. These measurements include formatting and validation
and do not establish persistent storage bandwidth. Compare your findings
with the [sample results](exercise-18-results.md).

## Limits of this format

The header helps reject a wrong version, precision or byte order.
It cannot make native representations portable. A reader must know the
numeric representation and array order. Length and finiteness checks
catch some corruption, but a damaged value can still look plausible.
As in Exercise 17, replacing a file can destroy the last valid checkpoint
if a write is interrupted. Keep a second generation for valuable runs.

In [Exercise 19](exercise-19.md), apply an elemental function to a saved
temperature snapshot to estimate a material property.
