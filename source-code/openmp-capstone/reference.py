"""Generate synthetic observations or evaluate the entire search using NumPy."""

import argparse
from pathlib import Path

import numpy as np


# Integer coordinates in sixteenths. The first coordinate varies fastest.
CENTRES = np.array([(x, y) for y in range(5, 12) for x in range(4, 13)])
SENSORS = np.array([(4, 6), (4, 12), (9, 14), (11, 11), (11, 5), (7, 3)])
SHAPE = (4, len(SENSORS))


def validate(n):
    if not 33 <= n <= 513 or (n - 1) % 32:
        raise ValueError("Use n = 32*m + 1 with 1 <= m <= 16")


def simulate(n, centre):
    """Return one row per observation time. NumPy indexes the plate by [y, x]."""
    validate(n)
    unit = (n - 1) // 16
    x, y = np.asarray(centre) * unit
    heater = np.s_[y-4*unit:y+4*unit+1, x-2*unit:x+2*unit+1]
    sx, sy = (SENSORS * unit).T
    angle = np.linspace(0, np.pi, n)
    phi = np.outer(np.sin(angle), np.sin(angle) + 0.25 * np.sin(2 * angle))
    phi[[0, -1], :] = 0
    phi[:, [0, -1]] = 0
    phi[heater] = 1.5
    new = np.zeros_like(phi)
    predictions = np.empty(SHAPE)
    for row in predictions:
        for _ in range(unit**2):
            new[1:-1, 1:-1] = 0.2 * (phi[1:-1, 1:-1] + phi[1:-1, 2:] + phi[1:-1, :-2]
                                      + phi[2:, 1:-1] + phi[:-2, 1:-1])
            new[heater] = 1.5
            phi, new = new, phi
        row[:] = phi[sy, sx]
    return predictions


def generate(path, n, centre=(7, 9), noise=0.0, seed=35):
    values = simulate(n, centre)
    if noise:
        values += np.random.default_rng(seed).normal(scale=noise, size=SHAPE)
    np.savetxt(path, values, header=str(n), comments="")
    return values


def read_observations(path):
    with path.open() as stream:
        n = int(stream.readline())
        validate(n)
        values = np.loadtxt(stream)
    if values.shape != SHAPE or not np.isfinite(values).all():
        raise ValueError("Expected four rows of six finite measurements")
    return n, values


def search(n, observed):
    predicted = np.array([simulate(n, centre) for centre in CENTRES])
    errors = np.sum((predicted - observed)**2, axis=(1, 2))
    return np.column_stack((CENTRES / 16, errors, predicted.reshape(len(CENTRES), -1)))


def read_results(path, n, observed):
    with path.open() as stream:
        if stream.readline().strip() != f"# grid {n}":
            raise ValueError("Grid does not match the observations")
        data = np.loadtxt(stream)
    if data.shape != (len(CENTRES), 3 + observed.size) or not np.isfinite(data).all():
        raise ValueError("Incomplete or non-finite search results")
    np.testing.assert_array_equal(data[:, :2], CENTRES / 16)
    errors = np.sum((data[:, 3:] - observed.ravel())**2, axis=1)
    np.testing.assert_allclose(data[:, 2], errors, rtol=1e-10, atol=1e-12)
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="action", required=True)
    make = modes.add_parser("generate", help="create a measurement file")
    make.add_argument("output", type=Path)
    make.add_argument("--grid", type=int, default=65)
    make.add_argument("--centre", type=int, nargs=2, default=(7, 9), help="x y in sixteenths")
    make.add_argument("--noise", type=float, default=0, help="standard deviation of independent Gaussian noise")
    make.add_argument("--seed", type=int, default=35)
    solve = modes.add_parser("solve", help="evaluate all 63 candidates")
    solve.add_argument("observations", type=Path)
    solve.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.action == "generate":
        if not np.any(np.all(CENTRES == args.centre, axis=1)):
            parser.error("Choose integer x from 4 to 12 and y from 5 to 11")
        if not np.isfinite(args.noise) or args.noise < 0:
            parser.error("Noise must be finite and nonnegative")
        generate(args.output, args.grid, args.centre, args.noise, args.seed)
    else:
        n, observed = read_observations(args.observations)
        data = search(n, observed)
        np.savetxt(args.output, data, header=f"grid {n}")
        print("Best x, y and squared error:", data[data[:, 2].argmin(), :3])


if __name__ == "__main__":
    main()
