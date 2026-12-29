"""Compare blocked and ordinary SIMD sweeps across tile and time-block boundaries."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np


def snapshot(executable, path, nx, ny, steps):
    subprocess.run([executable, "--nx", str(nx), "--ny", str(ny), "--dt", "1e-6",
                    "--steps", str(steps), "-o", path], check=True, timeout=15, stdout=subprocess.PIPE)
    with path.open() as stream:
        marker, x, y, dt, count = stream.readline().split()
    assert (marker, int(x), int(y), float(dt), int(count)) == ("#", nx, ny, 1e-6, steps)
    return np.loadtxt(path)


with TemporaryDirectory() as work:
    # One point, exact tile, one-point tails, then several full and partial tiles.
    for nx, ny in [(3, 3), (130, 34), (131, 35), (397, 107)]:
        for steps in (0, 1, 2, 3, 4, 5, 6, 11):
            reference = snapshot(sys.argv[1], Path(work) / "reference.txt", nx, ny, steps)
            blocked = snapshot(sys.argv[2], Path(work) / "blocked.txt", nx, ny, steps)
            np.testing.assert_allclose(blocked, reference, rtol=1e-10, atol=1e-12, equal_nan=False,
                                       err_msg=f"{nx} x {ny}, {steps} steps")
