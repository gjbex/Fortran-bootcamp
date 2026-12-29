"""Plot one empirical Roofline from an Exercise 28 benchmark CSV."""

import argparse
from pathlib import Path

import numpy as np
from matplotlib.figure import Figure

from benchmark import flops, grid, intensity


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    parser.add_argument("--threads", type=int, help="default to the largest recorded team")
    parser.add_argument("-o", type=Path, default=Path("roofline.png"))
    args = parser.parse_args()
    data = np.genfromtxt(args.csv, delimiter=",", names=True, ndmin=1)
    threads = int(data["threads"].max()) if args.threads is None else args.threads
    rows = data[data["threads"] == threads]
    if not len(rows):
        parser.error("No measurements for this thread count")
    bandwidth = np.median(rows["scale_GB_s"])
    compute = np.median(rows["compute_GFLOP_s"])
    ridge = compute / bandwidth
    nx, ny, _, steps = grid
    rate = (nx - 2) * (ny - 2) * steps * flops / np.median(rows["stencil_seconds"]) / 1e9
    model = min(compute, intensity * bandwidth)

    fig = Figure(figsize=(8, 4.5), layout="constrained")
    ax = fig.subplots()
    left, right = min(intensity, ridge) / 5, max(intensity, ridge) * 5
    ax.set_xscale("log")
    ax.set_yscale("log")
    ax.set_xlim(left, right)
    ax.set_ylim(min(left * bandwidth, rate) / 1.4, max(compute, rate) * 2)
    ax.grid(which="major", color="#dde4ea")
    ax.plot([left, ridge], [left * bandwidth, compute], lw=3, color="#00746d",
            label=f"Bandwidth   {bandwidth:.2f} GB/s")
    ax.plot([ridge, right], [compute, compute], lw=3, color="#254772",
            label=f"Arithmetic   {compute:.2f} GFLOP/s")
    ax.vlines(intensity, ax.get_ylim()[0], rate, color="#bd4318", linestyles="dotted")
    ax.scatter(intensity, rate, s=90, zorder=4, color="#bd4318", edgecolors="white",
               label=f"Stencil   {rate:.2f} GFLOP/s")
    ax.set_xlabel("Arithmetic intensity (FLOP per useful byte)")
    ax.set_ylabel("Performance (GFLOP/s)")
    ax.set_title(f"Heat stencil   /   {threads} thread{'s' if threads != 1 else ''}   /   "
                 f"estimate at {intensity:g} FLOP/B is {model:.2f} GFLOP/s", loc="left", pad=12)
    ax.legend(loc="lower right", framealpha=0.95)
    fig.savefig(args.o, dpi=160)


if __name__ == "__main__":
    main()
