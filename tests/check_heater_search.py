"""Check every candidate and sensor, including a different, noisy source."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

capstone = Path(__file__).resolve().parents[1] / "source-code/openmp-capstone"
sys.path.insert(0, str(capstone))
from benchmark import configurations, run
from reference import generate, read_observations, read_results, search


def main(exe):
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
    main(sys.argv[1])
