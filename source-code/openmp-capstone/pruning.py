"""Read and validate stage-two predictions, including partially evaluated trials."""

import numpy as np

from reference import CENTRES, SHAPE

POLICIES = ("static", "cyclic", "dynamic", "guided", "tasks")
MODES = ("off", "fixed", "shared")
ORDERS = ("natural", "centre", "random")


def permutation(order):
    indices = list(range(len(CENTRES)))
    if order == "centre":
        indices.insert(0, indices.pop(31))
    elif order == "random":
        state = 35
        for size in range(len(indices), 1, -1):
            state = (16807 * state) % 2147483647
            j = state % size
            indices[size-1], indices[j] = indices[j], indices[size-1]
    return np.array(indices)


def read_trials(path, n, observed):
    with path.open() as stream:
        if stream.readline().strip() != f"# grid {n}":
            raise ValueError("Wrong grid")
        tag, label, policy, mode, order, count = stream.readline().split()
        threads = int(count)
        if ((tag, label) != ("#", "pruning") or policy not in POLICIES or mode not in MODES
                or order not in ORDERS or threads < 1):
            raise ValueError("Invalid pruning header")
        data = np.loadtxt(stream)
    if data.shape != (len(CENTRES), 5 + observed.size) or not np.isfinite(data[:, :5]).all():
        raise ValueError("Invalid trial table")
    np.testing.assert_array_equal(data[:, :2], CENTRES / 16)
    steps, workers = data[:, 3:5].astype(int).T
    if (np.any(data[:, 3] != steps) or np.any(data[:, 4] != workers)
            or np.any((steps < 1) | (steps > SHAPE[0])) or np.any((workers < 0) | (workers >= threads))):
        raise ValueError("Invalid interval count or thread ID")
    predictions = data[:, 5:].reshape(-1, *SHAPE)
    used = np.arange(SHAPE[0]) < steps[:, None]
    if not np.isnan(predictions[~used]).all() or not np.isfinite(predictions[used]).all():
        raise ValueError("Missing or fabricated readings")
    errors = np.nansum((predictions - observed)**2, axis=(1, 2))
    np.testing.assert_allclose(data[:, 2], errors, rtol=1e-10, atol=1e-12)
    complete = steps == SHAPE[0]
    if not complete.any() or (mode == "off" and not complete.all()):
        raise ValueError("Missing complete trials")
    winner = np.where(complete, data[:, 2], np.inf).argmin()
    if np.any(data[~complete, 2] <= data[winner, 2]):
        raise ValueError("An unfinished trial could still win")
    return (policy, mode, order, threads), data, winner


def check_trials(path, n, observed, expected, config):
    actual, data, winner = read_trials(path, n, observed)
    if config != actual or winner != expected[:, 2].argmin():
        raise ValueError(f"Wrong team, configuration or winner for {config}")
    policy, mode, order, threads = actual
    sequence = permutation(order)
    steps, workers = data[:, 3:5].astype(int).T
    predictions = expected[:, 3:].reshape(-1, *SHAPE)
    used = np.arange(SHAPE[0]) < steps[:, None]
    np.testing.assert_allclose(data[:, 5:].reshape(-1, *SHAPE)[used], predictions[used],
                               rtol=1e-10, atol=1e-12)
    prefix = np.cumsum(((predictions - observed)**2).sum(axis=2), axis=1)
    if mode != "off":
        seed = sequence[0]
        if steps[seed] != SHAPE[0] or workers[seed] != 0:
            raise ValueError("Seed must run to completion on the primary thread")
        bound = np.full(len(steps), prefix[seed, -1])
        if mode == "shared" and threads == 1 and policy == "static":
            bound[sequence[1:]] = np.minimum.accumulate(prefix[sequence[:-1], -1])
        latest = 1 + (prefix[:, :-1] <= bound[:, None]).sum(axis=1)
        latest[seed] = SHAPE[0]
        if mode == "fixed" or (threads == 1 and policy == "static"):
            np.testing.assert_array_equal(steps, latest)
        elif np.any(steps > latest):
            raise ValueError("Exceeded the initial bound without stopping")
    return steps, workers, winner
