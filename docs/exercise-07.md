# Exercise 7 — Configure the simulation from the command line

**Goal** — Run the same executable on different grids, reject unstable
time steps before allocating the arrays and compare the results with
Python. Allow 20 minutes for the introduction and 20 minutes for practice.

The [starter](../source-code/exercise-07/skeleton/main.f90) uses the completed
[heat equation module](../source-code/exercise-06/solution/heat_equation.f90)
from Exercise 6. The numerical procedures already work with different
array shapes. All changes in this exercise belong in the starter.

## The command line

Use the same named options as the [Python solver](../source-code/python/heat.py).
The four numerical options are required and can appear in any order.

| Option | Meaning |
|---|---|
| `--nx`, `--ny` | Horizontal and vertical point counts, including edges. Each must be at least 3. |
| `--dt` | Positive, finite time step. Decimal and scientific notation such as `2e-4` are accepted. |
| `--steps` | Number of updates. Zero gives the initial field. This replaces the positional count from Exercise 6. |
| `-o FILE`, `--output FILE` | Save the final field, replacing the named file. Omit this option to print only the final time and maximum. |
| `-h`, `--help` | Show usage and exit. |

With the [build environment configured](building.md#first-build), try
the starter from the repository root.

```sh
pixi run build ex07
./build/debug/bin/ex07 --help
./build/debug/bin/ex07 --steps 100
```

The help describes the finished program. Initially only the step count
and output path are configurable. The old grid and weights are fixed.

## Minimum Fortran features

- **Run-time values.** A variable set from the command line cannot be a
  `parameter`. Compute dependent quantities after reading the options.
- **Arguments as text.** `command_argument_count()` counts the arguments
  after the executable name. `get_command_argument` retrieves one by
  position, starting at 1. The supplied [arguments module](../source-code/command_line/arguments.f90)
  uses these intrinsics to read a name and its value. `next_option`
  advances `position` for the next iteration of `do while`.
- **Selecting an option.** `select case (option)` chooses a branch using
  the name. The `case default` branch catches unknown names.
- **Converting text.** The supplied functions `integer_value` and
  `real_value` use an internal `read` with `iostat` to detect conversion
  errors. A valid number can still be unsuitable for the simulation.

## Complete the starter

1. In `read_options`, replace the fixed grid and time step with starting
   values outside the allowed ranges. Why does `steps` start at −1
   instead of zero?
2. Follow the `--steps` branch to handle `--nx`, `--ny` and `--dt`.
   Select the correct conversion function for each option.
3. After the option loop, check the dimensions and time step. Use
   `call fail('...')` with a message naming the offending option.
   Check the [stability limit](heat-equation.md#choosing-a-stable-time-step)
   before returning from `read_options`. The largest allowed `dt` is
   `0.5_real64 / (real(nx-1, real64)**2 + real(ny-1, real64)**2)`.
   Converting before squaring avoids overflowing a default integer.
4. In the main program, compute `dx` and `dy` by dividing the unit length
   by the interval count along each axis. Use real division. Recompute
   the weights `rx = dt / dx**2` and `ry = dt / dy**2`. Leave the time
   loop, swaps and output handling unchanged.

## Build and check

Use a grid that is taller than it is wide. This makes an accidental
exchange of the two axes easier to detect. In Bash, run

```sh
mkdir -p build/ex07
pixi run build ex07
./build/debug/bin/ex07 --nx 17 --ny 41 --dt 2e-4 --steps 7 -o build/ex07/field.txt
pixi run solve --nx 17 --ny 41 --dt 2e-4 --steps 7 -o build/ex07/reference.txt
pixi run compare build/ex07/reference.txt build/ex07/field.txt
```

Stop if any command fails. Expect **PASS** at time 0.0014 with a maximum
near 1.06373. If only the original grid passes, check for fixed spacings
or weights. Repeat with zero steps to isolate the initialisation.

Now try two runs without saving a file. Predict which one should fail.

```sh
./build/debug/bin/ex07 --dt 2e-4 --nx 17 --ny 41 --steps 7
./build/debug/bin/ex07 --dt 2e-4 --nx 33 --ny 81 --steps 7
```

The second grid halves both spacings. Its stability limit is four times
smaller, so the second command must reject `--dt` even without an output
file. To keep the same weights and final time, use `--dt 5e-5 --steps 28`.
The refined result may differ from the coarse result due to discretisation.

## Check your reasoning

Zero updates is a valid request, so zero cannot signal an omitted step
count. Validating after the option loop also lets the caller supply
`--dt` before the dimensions. With no output path, `output` remains
unallocated and the program skips the writer.

Compare your code with the [solution](../source-code/exercise-07/solution/main.f90).
Run `pixi run test -R ex07` to check the supplied solution. To run the
same checks on your own completed program, use

```sh
pixi run python tests/check_cli.py "$PWD/build/debug/bin/ex07"
```

Continue with [Exercise 8 — Group the simulation parameters](exercise-08.md).
