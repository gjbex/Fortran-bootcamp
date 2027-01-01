"""Plot a heater search and the discrepancies at the six sensors."""

import argparse
from pathlib import Path

import numpy as np
from matplotlib.patches import Rectangle

from reference import CENTRES, SENSORS, read_observations, read_results


def plot(n, observed, data, truth):
    import matplotlib.pyplot as plt

    best = data[np.argmin(data[:, 2])]
    x, y = best[:2] * 16
    residual = best[3:].reshape(observed.shape) - observed
    fig, (plate, scores, errors) = plt.subplots(1, 3, figsize=(13, 4.7), layout="constrained")
    fig.suptitle(f"Heater search   /   {n} × {n} grid     •     Best centre ({x:.0f}/16, {y:.0f}/16)"
                 f"     •     Squared error {best[2]:.3g}", fontsize=14, weight="bold")
    plate.set(title="Plate and sensors", xlim=(0, 16), ylim=(0, 16), aspect="equal",
              xlabel="x (sixteenths)", ylabel="y (sixteenths)")
    plate.set_xticks(range(0, 17, 4))
    plate.set_yticks(range(0, 17, 4))
    plate.set_facecolor("#edf4f6")
    plate.add_patch(Rectangle((x-2, y-4), 4, 8, color="#f4a261", label="Estimate"))
    if truth is not None:
        tx, ty = truth
        plate.add_patch(Rectangle((tx-2, ty-4), 4, 8, fill=False, edgecolor="#87320e",
                                  linestyle="--", linewidth=2, label="Actual"))
    for number, (i, j) in enumerate(SENSORS, 1):
        plate.scatter(i, j, color="#12364a", s=180, edgecolors="white")
        plate.text(i, j, str(number), color="white", ha="center", va="center", size=9)
    plate.legend(loc="upper center", bbox_to_anchor=(0.5, -0.18), ncol=2, frameon=False)

    image = scores.imshow(data[:, 2].reshape(7, 9), origin="lower", cmap="viridis_r",
                          extent=(3.5, 12.5, 4.5, 11.5), interpolation="nearest", vmin=0)
    scores.scatter(x, y, marker="x", s=100, linewidths=2, color="black")
    scores.set(title="Error at each candidate", xlabel="Centre x (sixteenths)",
               ylabel="Centre y (sixteenths)", xticks=range(4, 13), yticks=range(5, 12))
    fig.colorbar(image, ax=scores, orientation="horizontal", label="Sum of squared errors", pad=0.15)

    limit = max(np.abs(residual).max(), 1e-14)
    image = errors.imshow(residual, cmap="RdBu_r", vmin=-limit, vmax=limit, interpolation="nearest")
    errors.set(title="Residuals at the best centre", xlabel="Sensor", ylabel="Observation",
               xticks=range(6), xticklabels=range(1, 7), yticks=range(4), yticklabels=range(1, 5))
    fig.colorbar(image, ax=errors, orientation="horizontal", label="Predicted − measured temperature", pad=0.15)
    return fig


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("observations", type=Path)
    parser.add_argument("results", type=Path)
    parser.add_argument("--truth", nargs=2, type=int, help="known centre in sixteenths, for synthetic data")
    parser.add_argument("-o", "--output", type=Path, help="save a PNG instead of opening a window")
    args = parser.parse_args()
    if args.truth is not None and not np.any(np.all(CENTRES == args.truth, axis=1)):
        parser.error("The known centre must be on the search grid")
    if args.output:
        import matplotlib
        matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    n, observed = read_observations(args.observations)
    data = read_results(args.results, n, observed)
    fig = plot(n, observed, data, args.truth)
    if args.output:
        fig.savefig(args.output, format="png", dpi=150)
    else:
        plt.show()


if __name__ == "__main__":
    main()
