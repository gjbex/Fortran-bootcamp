# OpenMP teaching copy

Copy [openmp](openmp/) as a whole. Its standalone CMake project includes
the serial solver from Exercise 21 and the OpenMP starter from Exercise 22.
The files are ordinary copies that you can edit independently.

In the bootcamp checkout, run `pixi shell` at the repository root before
following the [build instructions](openmp/README.md).

## Maintaining the copies

The numbered exercises and shared modules are the originals. From the
repository root, check for differences with

```sh
pixi run python tools/teacher_sources.py
```

After changing the originals, save any teaching edits you want to keep
elsewhere. The following command **overwrites the listed Fortran copies**
in `openmp/`. It leaves the README and standalone build alone.

```sh
pixi run python tools/teacher_sources.py --refresh
```
