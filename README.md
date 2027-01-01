# Fortran-bootcamp
Repository for the participants to a Fortran Bootcamp.

Browse the [course website](https://gjbex.github.io/Fortran-bootcamp/)
or read the [course overview](docs/index.md) directly on GitHub.

First, [get the bootcamp files](docs/building.md#get-the-bootcamp-files)
using Git or a [ZIP download](https://github.com/gjbex/Fortran-bootcamp/archive/refs/heads/main.zip).
Then [install Pixi](docs/building.md#install-pixi) and
[build and test the exercises](#build-the-fortran-exercises).
Explore the [2D heat equation](docs/heat-equation.md) to run the Python
reference solver and compare results from the Fortran exercises.

Teachers can find the prerequisites and quick checks for each exercise in
the [modern Fortran guide](docs/teaching-fortran.md) and the
[OpenMP guide](docs/teaching-openmp.md).
The [OpenMP teaching directory](source-code/teachers/openmp/) contains
the standalone Exercise 21 serial solver and the Exercise 22 starter.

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

This repository covers 34 exercises in two parts.

- **Modern Fortran** — exercises 1–21
- **OpenMP** — exercises 22–34

The MPI instructor provides separate materials. The build environment
includes MPI support.

See the [course website](https://gjbex.github.io/Fortran-bootcamp/) or
[docs](docs/index.md) for the exercise instructions.

Each programming exercise directory under `source-code/` contains a `skeleton/`
directory for your work and a `solution/` directory for comparison.
Both use `main.f90` as the entry point.

Once [Pixi is installed](docs/building.md#install-pixi), it supplies GNU
Fortran, CMake and Ninja, plus MPICH on Linux and macOS. From the repository root, run

```sh
pixi install --locked
pixi run configure
pixi run test
```

This builds and tests the supplied solutions. See the [build guide](docs/building.md)
for individual targets, compiler selection and performance builds.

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
