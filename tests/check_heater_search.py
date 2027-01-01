"""Check every candidate and sensor, including a different, noisy source."""

import argparse
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

capstone = Path(__file__).resolve().parents[1] / "source-code/openmp-capstone"
sys.path.insert(0, str(capstone))
from benchmark import configurations, run
from benchmark_pruning import run_trial
from pruning import MODES, ORDERS, POLICIES
from reference import generate, read_observations, read_results, search


def check_pruning(exe, path, output, n, observed, expected):
    for i, policy in enumerate(POLICIES):
        for j, mode in enumerate(MODES):
            order = ORDERS[(i+j) % len(ORDERS)]
            config = (policy, mode, order, 4)
            metrics = run_trial(exe, path, output, config, n, observed, expected)
            _, intervals, updates, complete, pruned, _, *loads = metrics
            assert sum(loads) == intervals
            assert updates == intervals * ((n-1)//16)**2 * (n-2)**2
            assert complete + pruned == len(expected)
            assert (pruned == 0) == (mode == "off")
    for order in ORDERS:
        # A single static worker gives a deterministic history of improving bounds.
        run_trial(exe, path, output, ("static", "shared", order, 1), n, observed, expected)


def main(exe, pruning):
    with TemporaryDirectory() as work:
        path = Path(work) / "measurements.txt"
        output = Path(work) / "results.txt"
        for n, centre, noise in [(65, (7, 9), 0), (33, (12, 5), 0.002)]:
            if noise:
                generate(path, n, centre, noise)
            else:
                path.write_bytes((capstone / "observations.txt").read_bytes())
            grid, observed = read_observations(path)
            assert grid == n
            expected = search(n, observed)
            best = expected[:, 2].argmin()
            np.testing.assert_array_equal(expected[best, :2] * 16, centre)
            if pruning:
                check_pruning(exe, path, output, n, observed, expected)
                continue
            for config in configurations([4]):
                run(exe, config, path, output)
                result = read_results(output, n, observed)
                np.testing.assert_allclose(result, expected, rtol=1e-10, atol=1e-12)
                assert result[:, 2].argmin() == best

        for invalid in ("34", "33\n0 0", "33\n" + "/\n" * 4,
                        "33\n" + "NaN " * 6 + "\n" + "0 0 0 0 0 0\n" * 3):
            path.write_text(invalid)
            assert subprocess.run([exe, "serial", path, output], capture_output=True, timeout=10).returncode != 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exe")
    parser.add_argument("--pruning", action="store_true", help="check the early termination stage")
    args = parser.parse_args()
    main(args.exe, args.pruning)
