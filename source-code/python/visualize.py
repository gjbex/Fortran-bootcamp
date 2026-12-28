"""Plot a field or the signed difference between two fields."""

import argparse
from pathlib import Path

import matplotlib
import numpy as np

from compare import read_field, read_pair


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path, help="input snapshot")
    parser.add_argument("--quantity", choices=("temperature", "diffusivity"), default="temperature",
                        help="quantity stored in the input files (default: temperature)")
    parser.add_argument("candidate", nargs="?", type=Path,
                        help="plot candidate minus reference if supplied")
    parser.add_argument("-o", "--output", type=Path,
                        help="save a PNG instead of opening a window")
    args = parser.parse_args()
    if args.output:
        if args.output.suffix.lower() != ".png":
            parser.error("output filename must end in .png")
        matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    quantity = "Relative thermal diffusivity" if args.quantity == "diffusivity" else "Temperature"
    try:
        if args.candidate:
            time, reference, candidate = read_pair(args.reference, args.candidate)
            field = candidate - reference
            title = f"{args.candidate.name} − {args.reference.name}"
            label = quantity + " difference"
            cmap = "RdBu_r"
            limit = np.max(np.abs(field)) or 1.0
            low, high = -limit, limit
        else:
            time, field = read_field(args.reference)
            title = args.reference.name
            label = quantity
            cmap = "inferno"
            low, high = field.min(), field.max()
            if args.quantity == "temperature":
                low, high = min(0, low), max(0, high)
            if low == high:
                low, high = min(0, low), max(1, high)
    except (OSError, ValueError, OverflowError) as error:
        parser.error(str(error))

    ny, nx = field.shape
    x = np.linspace(0, 1, nx)
    y = np.linspace(0, 1, ny)
    fig, ax = plt.subplots(figsize=(7, 6), constrained_layout=True)
    mesh = ax.pcolormesh(x, y, field, shading="nearest", cmap=cmap, vmin=low, vmax=high)
    ax.set(xlim=(0, 1), ylim=(0, 1), aspect="equal", xlabel="x", ylabel="y")
    ax.set_title(f"{title}\nt = {time:.8g}   |   {nx} × {ny} points", pad=12)
    bar = fig.colorbar(mesh, ax=ax, label=label)
    if args.candidate and not field.any():
        bar.set_ticks([0])
        ax.set_title(f"{title}\nt = {time:.8g}   |   No difference on this grid")

    if args.output:
        try:
            fig.savefig(args.output, dpi=160)
        except OSError as error:
            parser.error(str(error))
    else:
        plt.show()


if __name__ == "__main__":
    main()
