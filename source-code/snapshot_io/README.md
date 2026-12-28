# Shared snapshot reader and writer

The [build system](../../docs/building.md) compiles
[Exercise 16's generic module](../exercise-16/solution/snapshot_io.f90)
and the shared [record routines](snapshot_records.f90) once per configuration.
Link the `snapshot_io` library to each exercise target to make its compiled
module available. For example, Exercise 1 uses

```cmake
target_link_libraries(ex01_solution PRIVATE snapshot_io bootcamp_options)
```

## Read a snapshot

```fortran
use iso_fortran_env, only: real64
use snapshot_io, only: read_snapshot
implicit none
real(real64), allocatable :: field(:, :)
real(real64) :: dt
integer :: steps
character(:), allocatable :: message

call read_snapshot('field.txt', field, dt, steps, message)
if (allocated(message)) error stop message
```

To read into single precision, also import `real32` and declare only
`field` as `real(real32)`. Keep `dt` in double precision. The declared
field kind selects the specific procedure. Values outside the finite
single-precision range are rejected before narrowing each row.

The reader allocates the grid using the dimensions in the header and
checks the metadata, row lengths and finite temperatures. On failure,
`field` is unallocated. Only use `dt` and `steps` after success. Both
procedures accept an optional diagnostic message as the fifth argument.

## Write a snapshot

Import `write_snapshot` with `use snapshot_io, only: write_snapshot`.
Pass the filename, a two-dimensional `real(real32)` or `real(real64)` temperature array
(horizontal index first, physical boundaries included, no halo cells),
the `real(real64)` time step and the integer number of completed steps.
The [snapshot format](../../docs/heat-equation.md#write-the-same-file-from-fortran)
is shared with the Python tools.

The four-argument call stops on failure. For a caller that needs to
recover, declare `character(:), allocatable :: message` and pass
`message` as the fifth argument. Test `allocated(message)` after each
call. It is true on failure and the string contains the diagnostic.

Validation follows the Python reader's rules before the file is opened.
Checking for non-finite temperatures costs one extra pass over the field.
The writer replaces the destination directly. A failed write or process
termination can leave a partial file. Only use the output after success.
