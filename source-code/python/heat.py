"""Compute the final temperature of the bootcamp plate."""

import argparse
import math
from pathlib import Path

import numpy as np


def validate(nx: int, ny: int, dt: float, steps: int) -> None:
    if nx < 3 or ny < 3:
        raise ValueError("each axis needs at least 3 points including the edges")
    if steps < 0:
        raise ValueError("steps must be non-negative")
    limit = 0.5 / ((nx - 1)**2 + (ny - 1)**2)
    if not 0 < dt <= limit:
        raise ValueError(f"stability requires 0 < dt <= {limit}")
    if not math.isfinite(dt * steps):
        raise ValueError("final time must be finite")


def solve(nx: int, ny: int, dt: float, steps: int) -> np.ndarray:
    validate(nx, ny, dt, steps)
    x = np.linspace(0, 1, nx)[1:-1]
    y = np.linspace(0, 1, ny)[1:-1, None]
    current = np.zeros((ny, nx))
    current[1:-1, 1:-1] = np.sin(np.pi * y) * (
        np.sin(np.pi * x) + 0.25 * np.sin(2 * np.pi * x)
    )
    following = np.zeros_like(current)
    rx = dt * (nx - 1)**2
    ry = dt * (ny - 1)**2

    for _ in range(steps):
        # Both buffers keep their zero edges throughout the simulation.
        center = current[1:-1, 1:-1]
        following[1:-1, 1:-1] = (
            center
            + rx * (current[1:-1, :-2] - 2 * center + current[1:-1, 2:])
            + ry * (current[:-2, 1:-1] - 2 * center + current[2:, 1:-1])
        )
        current, following = following, current
    return current


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--nx", type=int, required=True, help="x points including edges")
    parser.add_argument("--ny", type=int, required=True, help="y points including edges")
    parser.add_argument("--dt", type=float, required=True, help="time step size")
    parser.add_argument("--steps", type=int, required=True, help="updates (0 saves initial state)")
    parser.add_argument("-o", "--output", type=Path, help="save final field as text")
    args = parser.parse_args()
    try:
        field = solve(args.nx, args.ny, args.dt, args.steps)
        if args.output:
            header = f"{args.nx} {args.ny} {args.dt:.17g} {args.steps}"
            np.savetxt(args.output, field, header=header, fmt="%.17g")
    except (ValueError, OverflowError, OSError) as error:
        parser.error(str(error))
    print(f"time = {args.dt * args.steps:.12g}, maximum = {field.max():.12g}")


if __name__ == "__main__":
    main()
