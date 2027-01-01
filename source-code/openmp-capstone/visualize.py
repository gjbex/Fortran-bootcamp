"""Plot a heater search and the discrepancies at the six sensors."""

import argparse
from pathlib import Path

import numpy as np
from matplotlib.patches import Rectangle

from reference import CENTRES, SENSORS, read_observations, read_results
from pruning import read_trials


def plot(n, observed, data, truth, experiment=None):
    import matplotlib.pyplot as plt
    from matplotlib.colors import BoundaryNorm, ListedColormap

    if experiment:
        (policy, mode, order, threads), winner = experiment
        steps, workers = data[:, 3:5].astype(int).T
        complete = steps == len(observed)
        scores_grid = np.ma.array(data[:, 2], mask=~complete)
        fig, axes = plt.subplots(2, 3, figsize=(13, 8.6), layout="constrained")
        plate, scores, errors = axes[0]
        effort, assignment, loads = axes[1]
        title = f"{policy} / {mode} / {order}   •   {threads} threads"
        best = data[winner]
    else:
        scores_grid = data[:, 2]
        best = data[np.argmin(scores_grid)]
        fig, (plate, scores, errors) = plt.subplots(1, 3, figsize=(13, 4.7), layout="constrained")
        title = "Heater search"
    x, y = best[:2] * 16
    residual = best[-observed.size:].reshape(observed.shape) - observed
    fig.suptitle(f"{title}   /   {n} × {n} grid     •     Best centre ({x:.0f}/16, {y:.0f}/16)"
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

    grid = dict(origin="lower", extent=(3.5, 12.5, 4.5, 11.5), interpolation="nearest")
    labels = dict(xlabel="Centre x (sixteenths)", ylabel="Centre y (sixteenths)",
                  xticks=range(4, 13), yticks=range(5, 12))
    scores.set_facecolor("#d8dde3")
    image = scores.imshow(scores_grid.reshape(7, 9), cmap="viridis_r", **grid, vmin=0)
    scores.scatter(x, y, marker="x", s=100, linewidths=2, color="black")
    scores.set(title="Complete fits · grey = pruned" if experiment else "Error at each candidate", **labels)
    fig.colorbar(image, ax=scores, orientation="horizontal", label="Sum of squared errors", pad=0.15)

    limit = max(np.abs(residual).max(), 1e-14)
    image = errors.imshow(residual, cmap="RdBu_r", vmin=-limit, vmax=limit, interpolation="nearest")
    errors.set(title="Residuals at the best centre", xlabel="Sensor", ylabel="Observation",
               xticks=range(6), xticklabels=range(1, 7), yticks=range(4), yticklabels=range(1, 5))
    fig.colorbar(image, ax=errors, orientation="horizontal", label="Predicted − measured temperature", pad=0.15)
    if experiment:
        effort.set(title=f"{complete.sum()} complete · {(~complete).sum()} pruned", **labels)
        image = effort.imshow(steps.reshape(7, 9), cmap=plt.get_cmap("viridis", 4),
                              vmin=0.5, vmax=4.5, **grid)
        fig.colorbar(image, ax=effort, orientation="horizontal", ticks=range(1, 5),
                     label="Observation intervals computed", pad=0.15)
        colors = ListedColormap(plt.get_cmap("tab20")(np.arange(threads) % 20))
        norm = BoundaryNorm(np.arange(threads+1) - 0.5, threads)
        assignment.set(title="Thread per candidate", **labels)
        image = assignment.imshow(workers.reshape(7, 9), cmap=colors, norm=norm, **grid)
        ticks = range(0, threads, max(1, (threads+11)//12))
        fig.colorbar(image, ax=assignment, orientation="horizontal", ticks=ticks,
                     label="OpenMP thread ID", pad=0.15)
        counts = np.bincount(workers, weights=steps, minlength=threads)
        loads.bar(range(threads), counts, color=colors.colors)
        loads.set(title=f"{steps.sum()} of {len(steps)*len(observed)} intervals",
                  xlabel="OpenMP thread ID", ylabel="Intervals (including seed)", xticks=ticks)
        loads.set_box_aspect(7/9)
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
    with args.results.open() as stream:
        stream.readline()
        experiment = stream.readline().startswith("# pruning ")
    if experiment:
        config, data, winner = read_trials(args.results, n, observed)
        fig = plot(n, observed, data, args.truth, (config, winner))
    else:
        fig = plot(n, observed, read_results(args.results, n, observed), args.truth)
    if args.output:
        fig.savefig(args.output, format="png", dpi=150)
    else:
        plt.show()


if __name__ == "__main__":
    main()
