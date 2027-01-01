"""Refresh or check the standalone Fortran sources for the two teachers."""

import argparse
from pathlib import Path


source = Path(__file__).resolve().parents[1] / "source-code"
teachers = source / "teachers"


def copies():
    common = [
        "exercise-09/solution/simulation_config.f90",
        "command_line/arguments.f90",
        "command_line/command_line.f90",
        "snapshot_io/snapshot_records.f90",
        "exercise-16/solution/snapshot_io.f90",
    ]
    for topic, first in [("openmp", 22), ("mpi", 35)]:
        folder = teachers / topic
        for path in common:
            yield source / path, folder / Path(path).name
        for name in ("main.f90", "heat_equation.f90"):
            yield source / "exercise-21/solution" / name, folder / name
        for path in (source / f"exercise-{first}/skeleton").glob("*.f90"):
            yield path, folder / "starter" / path.name
    for path in ("exercise-37/solution/domain_decomposition.f90", "exercise-38/solution/main.f90"):
        yield source / path, teachers / "mpi/gather" / Path(path).name


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refresh", action="store_true", help="overwrite teacher copies from the exercises")
    args = parser.parse_args()
    stale = []
    for original, copy in copies():
        data = original.read_bytes()
        if copy.is_file() and copy.read_bytes() == data:
            continue
        if args.refresh:
            copy.parent.mkdir(parents=True, exist_ok=True)
            copy.write_bytes(data)
        else:
            stale.append(str(copy.relative_to(source)))
    if stale:
        raise SystemExit("Teacher copies differ from the exercises:\n" + "\n".join(stale))


if __name__ == "__main__":
    main()
