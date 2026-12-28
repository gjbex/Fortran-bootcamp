"""Verify scalar and whole-field evaluation of the relative diffusivity."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from heat import solve


def check(executable, work):
    source = work / "temperature.txt"
    result = work / "relative diffusivity.txt"
    for nx, ny, dt, steps in [(3, 3, 0.01, 0), (3, 3, 0.01, 1), (33, 25, 1e-4, 100)]:
        field = solve(nx, ny, dt, steps)
        np.savetxt(source, field, header=f"{nx} {ny} {dt:.17g} {steps}", fmt="%.17g")
        original = source.read_bytes()
        summary = subprocess.check_output([executable, source, result], text=True, timeout=15)
        assert source.read_bytes() == original
        with result.open() as stream:
            marker, x, y, interval, count = stream.readline().split()
        assert (marker, int(x), int(y), float(interval), int(count)) == ("#", nx, ny, dt, steps)
        expected = 1.0 + 0.1 * field
        np.testing.assert_allclose(np.loadtxt(result), expected, atol=1e-14, rtol=1e-13)
        values = dict(line.split(" = ") for line in summary.splitlines())
        np.testing.assert_allclose(float(values["at hottest point"]), expected.max(), rtol=1e-13)
        np.testing.assert_allclose(float(values["minimum"]), expected.min(), rtol=1e-13)
        np.testing.assert_allclose(float(values["maximum"]), expected.max(), rtol=1e-13)

    failed = subprocess.run([executable, source, source], capture_output=True, timeout=15)
    assert failed.returncode != 0 and source.read_bytes() == original


with TemporaryDirectory() as directory:
    check(Path(sys.argv[1]).resolve(), Path(directory))
