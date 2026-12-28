"""Compare two heat equation snapshots at the same physical time."""

import argparse
import math
from pathlib import Path

import numpy as np

from heat import validate


def read_field(path: Path) -> tuple[float, np.ndarray]:
    with path.open() as stream:
        marker, nx, ny, dt, steps = stream.readline().split()
        if marker != "#":
            raise ValueError(f"{path}: expected # nx ny dt steps")
        nx, ny, dt, steps = int(nx), int(ny), float(dt), int(steps)
        validate(nx, ny, dt, steps)
        field = np.loadtxt(stream)
    if field.shape != (ny, nx) or not np.isfinite(field).all():
        raise ValueError(f"{path}: expected {ny} rows of {nx} finite temperatures")
    return dt * steps, field


def sample(field: np.ndarray, shape: tuple[int, int]) -> np.ndarray:
    """Interpolate along each axis in turn on the unit square."""
    for axis, size in enumerate(shape):
        if field.shape[axis] != size:
            old = np.linspace(0, 1, field.shape[axis])
            new = np.linspace(0, 1, size)
            field = np.apply_along_axis(lambda line: np.interp(new, old, line), axis, field)
    return field


def read_pair(first: Path, second: Path) -> tuple[float, np.ndarray, np.ndarray]:
    """Return both fields at a common time and on a common grid."""
    time, reference = read_field(first)
    other_time, candidate = read_field(second)
    if not math.isclose(time, other_time, rel_tol=1e-12):
        raise ValueError(f"different final times: {time} and {other_time}")
    shape = tuple(map(min, reference.shape, candidate.shape))
    return time, sample(reference, shape), sample(candidate, shape)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--atol", type=float, default=1e-12, help="absolute tolerance")
    parser.add_argument("--rtol", type=float, default=1e-10, help="relative tolerance")
    args = parser.parse_args()
    if not all(math.isfinite(t) and t >= 0 for t in (args.atol, args.rtol)):
        parser.error("tolerances must be finite and non-negative")
    try:
        _, reference, candidate = read_pair(args.reference, args.candidate)
    except (OSError, ValueError, OverflowError) as error:
        parser.error(str(error))
    shape = reference.shape
    error = np.abs(candidate - reference)
    passed = np.allclose(candidate, reference, atol=args.atol, rtol=args.rtol)
    print(f"{shape[1]} x {shape[0]} points, max absolute error = {error.max():.6g}")
    print("PASS" if passed else "FAIL")
    raise SystemExit(0 if passed else 1)


if __name__ == "__main__":
    main()
