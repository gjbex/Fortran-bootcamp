"""Check early stopping against a one-interior-point problem and a rectangular grid."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np


reference = Path(__file__).resolve().parents[1] / "source-code" / "python" / "heat.py"
commands = [[str(Path(sys.argv[1]).resolve())], [sys.executable, str(reference)]]


def run(command, path, nx, ny, dt, limit, tolerance, expected_steps, reason):
    args = [*command, "--nx", str(nx), "--ny", str(ny), "--dt", str(dt),
            "--steps", str(limit), "--tolerance", str(tolerance), "-o", str(path)]
    summary = subprocess.check_output(args, text=True, timeout=15)
    assert f"steps = {expected_steps}, stop = {reason}" in summary, summary
    values = dict(item.split(" = ") for line in summary.splitlines() for item in line.split(", "))
    np.testing.assert_allclose(float(values["time"]), expected_steps * dt)
    with path.open() as stream:
        marker, x, y, interval, count = stream.readline().split()
    assert (marker, int(x), int(y), float(interval), int(count)) == ("#", nx, ny, dt, expected_steps)
    assert ("max_rate" in values) == (expected_steps > 0)
    return np.loadtxt(path), float(values.get("max_rate", "nan"))


with TemporaryDirectory() as directory:
    work = Path(directory)
    fields = []
    for index, command in enumerate(commands):
        # At dt = 1/32 the only interior temperature halves on each update.
        for limit, tolerance, steps, reason in [
            (0, 4, 0, "step limit"), (10, 20, 1, "tolerance"),
            (10, 8, 2, "tolerance"), (10, 4, 3, "tolerance"),
            (3, 4, 3, "tolerance"), (2, 4, 2, "step limit")
        ]:
            path = work / f"{index}-{limit}.txt"
            field, rate = run(command, path, 3, 3, 1/32, limit, tolerance, steps, reason)
            expected = np.zeros((3, 3))
            expected[1, 1] = 0.5**steps
            np.testing.assert_allclose(field, expected, atol=1e-14)
            if steps:
                np.testing.assert_allclose(rate, 32 * 0.5**steps)

        field, rate = run(command, work / f"{index}.txt", 33, 25, 1e-4, 5000, 0.1, 2679, "tolerance")
        np.testing.assert_allclose(rate, 0.0998598925432, rtol=1e-9)
        fields.append(field)

        for invalid in ("0", "-1", "nan", "inf", "bad"):
            result = subprocess.run([*command, "--nx", "3", "--ny", "3", "--dt", "0.01",
                                     "--steps", "1", "--tolerance", invalid],
                                    text=True, capture_output=True, timeout=15)
            assert result.returncode == 2 and "--tolerance" in result.stderr, result
    np.testing.assert_allclose(*fields, rtol=1e-10, atol=1e-12)
