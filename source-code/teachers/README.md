# Teaching copies

Copy either [openmp](openmp/) or [mpi](mpi/) as a whole. Each has a
standalone CMake project. The files are ordinary copies so teachers
can take one directory to another machine and edit it independently.
Both start with the same serial solver from Exercise 21. OpenMP shares
the grid among threads. MPI distributes it among processes.

In the bootcamp checkout, run `pixi shell` at the repository root before
following either directory's instructions. The default Pixi environment
includes MPI on Linux and macOS.

## Maintaining the copies

The numbered exercises and shared modules are the originals. From the
repository root, check for differences with

```sh
pixi run python tools/teacher_sources.py
```

After changing the originals, save any teaching edits you want to keep
elsewhere. The following command **overwrites the listed Fortran copies**
in both directories. It leaves the READMEs and standalone builds alone.

```sh
pixi run python tools/teacher_sources.py --refresh
```
