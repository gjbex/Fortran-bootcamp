"""Compute the final temperature of the bootcamp plate."""

import argparse
import math
from pathlib import Path
from typing import Optional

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
    """Return the fixed-step field used by the earlier exercises."""
    return simulate(nx, ny, dt, steps)[0]


def simulate(
    nx: int, ny: int, dt: float, steps: int, tolerance: Optional[float] = None, *, heater: bool = False
) -> tuple[np.ndarray, int, Optional[float]]:
    """Return the latest field, completed steps and last measured rate."""
    validate(nx, ny, dt, steps)
    if tolerance is not None and not (math.isfinite(tolerance) and tolerance > 0):
        raise ValueError("--tolerance must be finite and positive")
    x = np.linspace(0, 1, nx)[1:-1]
    y = np.linspace(0, 1, ny)[1:-1, None]
    current = np.zeros((ny, nx))
    current[1:-1, 1:-1] = np.sin(np.pi * y) * (
        np.sin(np.pi * x) + 0.25 * np.sin(2 * np.pi * x)
    )
    following = np.zeros_like(current)
    if heater:
        # Compare integer indices to scaled bounds, including points on the perimeter.
        ix = np.arange(nx)
        iy = np.arange(ny)[:, None]
        patch = ((3 * (nx - 1) <= 8 * ix) & (8 * ix <= 5 * (nx - 1))
                 & (ny - 1 <= 4 * iy) & (4 * iy <= 3 * (ny - 1)))
        if not patch.any():
            raise ValueError("no grid point lies in the heater; refine the grid")
        current[patch] = 1.5
    rx = dt * (nx - 1)**2
    ry = dt * (ny - 1)**2

    completed = 0
    rate = None
    for completed in range(1, steps + 1):
        # Both buffers keep their zero edges throughout the simulation.
        center = current[1:-1, 1:-1]
        following[1:-1, 1:-1] = (
            center
            + rx * (current[1:-1, :-2] - 2 * center + current[1:-1, 2:])
            + ry * (current[:-2, 1:-1] - 2 * center + current[2:, 1:-1])
        )
        if heater:
            following[patch] = 1.5
        current, following = following, current
        if tolerance is not None:
            rate = float(np.max(np.abs(current - following))) / dt
            if rate <= tolerance:
                break
    return current, completed, rate


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--nx", type=int, required=True, help="x points including edges")
    parser.add_argument("--ny", type=int, required=True, help="y points including edges")
    parser.add_argument("--dt", type=float, required=True, help="time step size")
    parser.add_argument("--steps", type=int, required=True, help="maximum updates (0 saves initial state)")
    parser.add_argument("--tolerance", type=float, help="stop when the maximum absolute rate is at most this value")
    parser.add_argument("--heater", action="store_true", help="hold the Exercise 20 rectangle at 1.5")
    parser.add_argument("-o", "--output", type=Path, help="save final field as text")
    args = parser.parse_args()
    try:
        field, completed, rate = simulate(args.nx, args.ny, args.dt, args.steps, args.tolerance,
                                          heater=args.heater)
        if args.output:
            header = f"{args.nx} {args.ny} {args.dt:.17g} {completed}"
            np.savetxt(args.output, field, header=header, fmt="%.17g")
    except (ValueError, OverflowError, OSError) as error:
        parser.error(str(error))
    if args.tolerance is not None:
        reason = "tolerance" if rate is not None and rate <= args.tolerance else "step limit"
        print(f"steps = {completed}, stop = {reason}")
        if rate is not None:
            print(f"max_rate = {rate:.12g}")
    print(f"time = {args.dt * completed:.12g}, maximum = {field.max():.12g}")


if __name__ == "__main__":
    main()
