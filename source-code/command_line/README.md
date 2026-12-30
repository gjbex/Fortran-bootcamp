# Shared command-line module

The [command_line module](command_line.f90) exports the derived type
`simulation_parameters` and the procedure `read_options`. The
[Exercise 8 solution](../exercise-08/solution/main.f90) shows a complete caller.

The library compiles [Exercise 9's simulation_config.f90](../exercise-09/solution/simulation_config.f90)
and re-exports its type through `command_line`. Later exercises only need
to link the library. After validation, call `params%dx()` and
`params%dy()` for the grid spacings and `params%rx()` and `params%ry()`
for the stencil weights. See [Exercise 9](../../docs/exercise-09.md).

```fortran
use command_line, only: simulation_parameters, read_options
implicit none

type(simulation_parameters) :: params
character(:), allocatable :: output

call read_options(params, output)
```

Read the options before computing grid spacings or allocating arrays.
On return, `params%nx` and `params%ny` include the edges and are at least
three. `params%dt` is a positive, finite `real(real64)` within the
[explicit scheme's stability limit](../../docs/heat-equation.md#choosing-a-stable-time-step).
`params%steps` is a non-negative integer. All four options are required.

The optional `-o` or `--output` flag sets the path. Pass the `output`
argument to enable the flag. It remains unallocated when the flag is absent.
The caller decides when to write the snapshot.

```fortran
if (allocated(output)) call write_snapshot(output, temperature, params%dt, params%steps)
```

## Optional stopping tolerance

[Exercise 14](../../docs/exercise-14.md) declares a `real(real64)` variable
named `tolerance` and calls `read_options(params, output, tolerance=tolerance)`.
Passing this optional argument enables `--tolerance RATE`. An explicit
rate must be finite and positive. The parser returns zero if the option
is absent. Earlier callers omit the argument and reject the option.

With early stopping, `params%steps` is the maximum number of updates.
Pass the completed count to `write_snapshot` in place of `params%steps`.

## Optional checkpoint and restart support

[Exercise 17](../../docs/exercise-17.md) imports `checkpoint_options`,
declares `type(checkpoint_options) :: checkpoint` and passes
`checkpoint=checkpoint` to `read_options`. This enables three options.

* `--checkpoint FILE` sets `checkpoint%filename`.
* `--checkpoint-interval K` sets `checkpoint%interval`. Supply both
  saving options together or omit them both to leave the interval zero.
* `--restart FILE` allocates `checkpoint%restart` and replaces the
  three grid options. Read the snapshot and recover the dimensions
  and time step before calling the parameter functions. Keep the saved
  count separate from the required total target `params%steps`.

Callers that omit the optional argument retain the original interface.

## Reuse in another exercise

Add `command_line` to the exercise's library list. For a starter and
solution that use the existing heat equation module, follow the
[Exercise 8 CMake file](../exercise-08/CMakeLists.txt). The
`add_exercise` helper already links `snapshot_io`.

The [arguments module](arguments.f90) supplies the low-level routines used
in Exercises 7 and 8. Later exercises can import only `command_line`.

## Returning a status to MPI callers

By default, help prints usage and stops successfully. Invalid arguments
produce a diagnostic on standard error and stop with code 2.
Pass an integer as `status=` to return instead. The parser still prints
help or the diagnostic. Only use the parsed values on `options_ok`.

In [Exercise 36](../../docs/exercise-36.md), rank zero calls
`read_options(params, status=status)` and broadcasts the result. All
processes then agree whether to continue (`options_ok`), finish normally
(`options_help`) or finish with an error (`options_error`). The parser
itself has no MPI dependency.

Run `pixi run test -R 'ex08_cli|ex36_broadcast'` to check both interfaces.
