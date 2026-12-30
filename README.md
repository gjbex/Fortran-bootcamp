# Fortran-bootcamp
Repository for the participants to a Fortran Bootcamp.

Browse the [course website](https://gjbex.github.io/Fortran-bootcamp/)
or read the [course overview](docs/index.md) directly on GitHub.

Start with the [2D heat equation](docs/heat-equation.md) to run the Python
reference solver and compare results from the Fortran exercises.

Teachers can find the prerequisites and quick checks for each exercise in
the [modern Fortran guide](docs/teaching-fortran.md) and the
[OpenMP guide](docs/teaching-openmp.md).

## Preview and publish the documentation

The documentation has a separate Pixi environment. Run these commands
from the repository root to build the site and preview it locally.

```sh
pixi install --locked -e docs
pixi run -e docs docs-build
pixi run -e docs docs-serve
```

Open the address printed by the server. Edit Markdown in `docs/` and add
new pages to the navigation in [mkdocs.yml](mkdocs.yml). The strict build
checks navigation, links and anchors. Keep relative links to starter and
solution files in the Markdown. The [site build](tools/docs.py) checks
those paths and turns them into GitHub links. The generated `site/`
directory is ignored by Git.

For the first deployment, select **Settings → Pages → Build and deployment
→ Source → GitHub Actions** in the GitHub repository. The
[Pages workflow](.github/workflows/pages.yml) checks pull requests and
publishes successful builds from `main`. To publish again, run **Bootcamp
documentation** manually on `main` in the Actions tab.

## Build the Fortran exercises

Each exercise directory under `source-code/` contains a `skeleton/`
directory for your work and a `solution/` directory for comparison.
Both use `main.f90` as the entry point.

Install [Pixi](https://pixi.sh/). The default environment includes GNU
Fortran, CMake and Ninja, plus MPICH on Linux and macOS. From the repository root, run

```sh
pixi install --locked
pixi run configure
pixi run test
```

This builds and tests the supplied solutions. See the [build guide](docs/building.md)
for individual targets, compiler selection and performance builds.
In [Exercise 1](docs/exercise-01.md), initialise the plate using a
two-dimensional Fortran array and nested loops. In
[Exercise 2](docs/exercise-02.md), advance the temperature by one time
step using a five-point stencil. In [Exercise 3](docs/exercise-03.md),
extract the initialisation into a subroutine and reuse it on a second grid.
In [Exercise 4](docs/exercise-04.md), repeat the update and swap the two
arrays between time steps. In [Exercise 5](docs/exercise-05.md), compute
one time step with an array-valued function. In
[Exercise 6](docs/exercise-06.md), move both numerical procedures into
a module and use it from two programs. In [Exercise 7](docs/exercise-07.md),
configure the grid and time step with the Python solver's command-line options.
In [Exercise 8](docs/exercise-08.md), group the four simulation parameters
in a Fortran derived type. Its solution uses the shared
[command-line module](source-code/command_line/README.md) and
[snapshot writer](source-code/snapshot_io/README.md).
In [Exercise 9](docs/exercise-09.md), use type-bound functions to compute
the grid spacings and stencil weights.
In [Exercise 10](docs/exercise-10.md), measure how the loop order affects
the performance of the five-point stencil.
In [Exercise 11](docs/exercise-11.md), compare array syntax with explicit
loops for the same stencil.
In [Exercise 12](docs/exercise-12.md), express independent spatial updates
with `do concurrent` and benchmark all three implementations together.
In [Exercise 13](docs/exercise-13.md), analyse a saved temperature field
using reductions, optional arguments and keyword arguments.
In [Exercise 14](docs/exercise-14.md), stop the simulation when the
maximum absolute rate of temperature change falls to a chosen tolerance or below.
In [Exercise 15](docs/exercise-15.md), compare single and double precision
and optionally investigate performance and convergence.
In [Exercise 16](docs/exercise-16.md), use generic interfaces to read
and write snapshots in either precision.
In [Exercise 17](docs/exercise-17.md), save periodic text checkpoints
and resume an interrupted simulation.
In [Exercise 18](docs/exercise-18.md), implement binary stream checkpoints
and compare their [performance](docs/exercise-18-results.md) with text I/O.
In [Exercise 19](docs/exercise-19.md), use an elemental function to
compute relative thermal diffusivity from a saved temperature field.
In [Exercise 20](docs/exercise-20.md), use masked array operations to
hold a rectangular region at a fixed temperature.
In [Exercise 21](docs/exercise-21.md), compare an array-valued function
and a subroutine for one time step and inspect the [benchmark results](docs/exercise-21-results.md).

[From `do concurrent` to OpenMP](docs/do-concurrent-openmp.md) revisits
the Exercise 12 stencil with automatic CPU threading and measures scaling.
In [Exercise 22](docs/exercise-22.md), parallelise just the interior
stencil with OpenMP and [compare the results](docs/exercise-22-results.md)
with both automatic builds.
In [Exercise 23](docs/exercise-23.md), keep one team for the time loop
and [compare timings](docs/exercise-23-results.md) with Exercise 22.
In [Exercise 24](docs/exercise-24.md), alternate grid roles on odd and
even steps and [measure the effect](docs/exercise-24-results.md) of
removing the shared swap and its barrier.
In [Exercise 25](docs/exercise-25.md), use an OpenMP maximum reduction
to stop the team when the temperature changes slowly enough.
In [Exercise 26](docs/exercise-26.md), fuse the reduction with the stencil
and [compare timings](docs/exercise-26-results.md) with the separate passes.
In [Exercise 27](docs/exercise-27.md), add OpenMP SIMD directives to the
inner loops and [compare timings](docs/exercise-27-results.md) with Exercise 26.
In [Exercise 28](docs/exercise-28.md), build an empirical Roofline and
[investigate why the stencil stops scaling](docs/exercise-28-results.md).
In [Exercise 29](docs/exercise-29.md), reuse data across three time steps
and [compare temporal blocking with Exercise 27](docs/exercise-29-results.md).
In [Exercise 30](docs/exercise-30.md), inspect row ownership with the OpenMP
runtime API and [compare schedules](docs/exercise-30-results.md) on two workloads.
In [Exercise 31](docs/exercise-31.md), diagnose a race in a shared counter
and [compare atomic updates, critical regions and reductions](docs/exercise-31-results.md).
In [Exercise 32](docs/exercise-32.md), reduce a temperature histogram
and [measure the reproducibility of two parallel means](docs/exercise-32-results.md).
In [Exercise 33](docs/exercise-33.md), compute independent material properties
and [measure the cost of an extra barrier](docs/exercise-33-results.md).
In [Exercise 34](docs/exercise-34.md), capture tile coordinates with
`firstprivate` and [compare explicit tasks with static worksharing](docs/exercise-34-results.md).
The [optional triangular plate](docs/exercise-34-triangle.md) explores
how filtering empty tiles affects four ways of scheduling the work.
In [Exercise 35](docs/exercise-35.md), launch several MPI processes and
identify each one using its rank in the world communicator.
In [Exercise 36](docs/exercise-36.md), read the simulation parameters on
rank zero and distribute them to all processes with `MPI_Bcast`.
In [Exercise 37](docs/exercise-37.md), divide the interior rows among
MPI processes and initialise each local field using global coordinates.
In [Exercise 38](docs/exercise-38.md), gather the strips on rank zero
with `MPI_Gatherv` and compare the resulting snapshot with Python.
The [MPI exercise checklist](MPI_TODO.md) lists the features introduced
in each exercise and tracks the remaining core and optional work.

## Python tools

With [Pixi](https://pixi.sh/) installed, run the following from the repository
root to set up the Python tools and try them on two grids.

```sh
pixi install --locked
pixi run solve --nx 33 --ny 25 --dt 0.0001 --steps 100 -o coarse.txt
pixi run solve --nx 65 --ny 49 --dt 0.000025 --steps 400 -o fine.txt
pixi run compare fine.txt coarse.txt --atol 0.00005
pixi run stats coarse.txt --threshold 0.5 --profiles
pixi run visualize coarse.txt -o temperature.png
pixi run visualize fine.txt coarse.txt -o difference.png
```

Omit `-o filename.png` to open a plot on screen when a graphical display
is available. Use `pixi run compare --help` or `pixi run visualize --help`
for more options. For a compiler-free installation, use the
[`system` environment](docs/building.md#using-a-system-or-cluster-compiler).
