# Shared snapshot writer

The [build system](../../docs/building.md) compiles
[snapshot_io.f90](snapshot_io.f90) once per configuration as a static
library. Link the library to each exercise target to make its compiled
module available. For example, Exercise 1 uses

```cmake
target_link_libraries(ex01_solution PRIVATE snapshot_io bootcamp_options)
```

Import `write_snapshot` with `use snapshot_io, only: write_snapshot`.
Pass the filename, a two-dimensional `real(real64)` temperature array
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
