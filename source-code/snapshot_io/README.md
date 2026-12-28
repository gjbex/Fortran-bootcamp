# Shared snapshot writer

Compile [snapshot_io.f90](snapshot_io.f90) before any exercise that uses
it. For example, from the repository root with GNU Fortran and Bash,
compile the module once and link its object file into each program.

```sh
mkdir -p build
gfortran -std=f2018 -J build -c source-code/snapshot_io/snapshot_io.f90 -o build/snapshot_io.o
gfortran -std=f2018 -I build source-code/exercise-01/solution.f90 build/snapshot_io.o -o build/initial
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
