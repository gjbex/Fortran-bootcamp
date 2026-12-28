"""Check both snapshot statistics programs without running a simulation."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

REFERENCE = Path(__file__).resolve().parents[1] / "source-code/python/temperature_stats.py"


def report(program, path, *options):
    result = subprocess.run([*program, path, *options], text=True, stdout=subprocess.PIPE, check=True)
    return dict(line.split(" = ", 1) for line in result.stdout.splitlines())


def check(program, path, expected, *options):
    actual = report(program, path, *options)
    if actual.keys() != expected.keys():
        raise AssertionError(f"Expected {expected}, received {actual}")
    for key, value in expected.items():
        if isinstance(value, list):
            profile = [float(item) for item in actual[key].split()]
            np.testing.assert_allclose(profile, value, atol=1e-12, rtol=1e-10, err_msg=key)
        elif isinstance(value, float):
            np.testing.assert_allclose(float(actual[key]), value, atol=1e-12, rtol=1e-10, err_msg=key)
        elif actual[key] != value:
            raise AssertionError(f"{key}: expected {value}, received {actual[key]}")


def exercise(program, work):
    path = work / "two peaks.txt"
    # Tied maxima at (4,2) and (2,3) distinguish the two traversal orders.
    field = np.zeros((4, 5))
    field[1, 1:4] = [-0.25, 0.5, 1.0]
    field[2, 1] = 1.0
    np.savetxt(path, field, header="5 4 0.01 3")
    peak = {"grid": "5 x 4", "time": 0.03, "maximum": 1.0, "location": "(4, 2)"}
    full = dict(peak, minimum=-0.25, mean=2.25 / 20, threshold=0.5, above="2")
    check(program, path, full)
    check(program, path, peak, "--peak-only")
    profiles = {
        "mean over x (by y)": [0, 0.25, 0.2, 0],
        "mean over y (by x)": [0, 0.1875, 0.125, 0.25, 0],
    }
    check(program, path, {**full, **profiles}, "--profiles")
    conflict = subprocess.run([*program, path, "--profiles", "--peak-only"], capture_output=True)
    if conflict.returncode != 2:
        raise AssertionError("Expected conflicting output modes to be rejected")
    check(program, path, dict(full, threshold=1.0, above="0"), "--threshold", "1")
    check(program, path, dict(full, threshold=-0.1, above="19"), "--threshold", "-0.1")

    # Rows longer than the Fortran reader's input buffer.
    np.savetxt(path, np.zeros((3, 513)), header="513 3 1e-6 0")
    check(program, path, dict(full, grid="513 x 3", time=0.0, maximum=0.0, minimum=0.0,
                              mean=0.0, location="(1, 1)", above="0"))

    for text in ("bad header\n", "# 3 3 1 0\n" + "0 0 0\n" * 3,
                 "# 3 3 0.01 0\n" + "0 0 0\n" * 2,
                 "# 3 3 0.01 0\n" + "0 0 0\n" * 4,
                 "# 3 3 0.01 0\n0 0 0\n0 NaN 0\n0 0 0\n",
                 "# 3 3 0.01 0\n0 0 0\n0 0\n0 0 0 0\n"):
        path.write_text(text)
        result = subprocess.run([*program, path], capture_output=True, text=True)
        if result.returncode != 2 or not result.stderr:
            raise AssertionError(f"Expected a diagnostic for {text!r}, got {result}")


if __name__ == "__main__":
    with TemporaryDirectory() as directory:
        for command in ([sys.executable, REFERENCE], [Path(sys.argv[1]).resolve()]):
            exercise(command, Path(directory))
    print("PASS")
