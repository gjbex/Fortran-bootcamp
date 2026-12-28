"""Summarise the grid points in one saved temperature field."""

import argparse
import math
from pathlib import Path

import numpy as np

from compare import read_field


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--threshold", type=float, default=0.5,
                        help="count points strictly above this value (default 0.5)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--peak-only", action="store_true",
                      help="report grid, time, maximum and one-based location")
    mode.add_argument("--profiles", action="store_true",
                      help="add the mean over x for each row and over y for each column")
    args = parser.parse_args()
    if not math.isfinite(args.threshold):
        parser.error("--threshold must be finite")
    try:
        time, field = read_field(args.file)
    except (OSError, ValueError, OverflowError) as error:
        parser.error(str(error))

    # NumPy's first maximum in row-major order matches Fortran's first
    # maximum in column-major order because the file reader reverses the axes.
    ny, nx = field.shape
    j, i = np.unravel_index(np.argmax(field), field.shape)
    print(f"grid = {nx} x {ny}")
    print(f"time = {time:.16e}")
    print(f"maximum = {field[j, i]:.16e}")
    print(f"location = ({i + 1}, {j + 1})")
    if not args.peak_only:
        print(f"minimum = {field.min():.16e}")
        print(f"mean = {field.mean():.16e}")
        print(f"threshold = {args.threshold:.16e}")
        print(f"above = {np.count_nonzero(field > args.threshold)}")
    if args.profiles:
        # field[j, i] stores y along axis 0 and x along axis 1.
        print("mean over x (by y) =", *(f"{v:.16e}" for v in field.mean(axis=1)))
        print("mean over y (by x) =", *(f"{v:.16e}" for v in field.mean(axis=0)))


if __name__ == "__main__":
    main()
