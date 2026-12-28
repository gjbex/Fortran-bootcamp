"""Check mask geometry, fixed temperatures, free points and the stopping decision."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

tools = Path(__file__).resolve().parents[1] / "source-code" / "python"


def check(work, solvers):
    reference = work / "reference.txt"
    candidate = work / "candidate.txt"
    for nx, ny, steps, count, tolerance in [
        (9, 5, 0, 9, None), (9, 5, 1, 9, None), (10, 8, 17, 8, None),
        (33, 25, 100, 117, None), (3, 3, 10, 1, 0.1)
    ]:
        args = ["--nx", str(nx), "--ny", str(ny), "--dt", "0.0001", "--steps", str(steps)]
        if tolerance is not None:
            args.extend(["--tolerance", str(tolerance)])
        subprocess.run([sys.executable, tools / "heat.py", "--heater", *args, "-o", reference],
                       check=True, timeout=15)
        expected = np.loadtxt(reference)
        x = np.linspace(0, 1, nx)
        y = np.linspace(0, 1, ny)[:, None]
        heater = (np.abs(x - 0.5) <= 0.125) & (np.abs(y - 0.5) <= 0.25)
        assert heater.sum() == count
        for solver, atol in solvers:
            summary = subprocess.check_output([solver, *args, "-o", candidate], text=True, timeout=15)
            with candidate.open() as stream:
                marker, columns, rows, dt, completed = stream.readline().split()
            assert (marker, int(columns), int(rows), float(dt)) == ("#", nx, ny, 0.0001)
            # On the 3 x 3 grid every point is fixed. The first update has zero rate.
            assert int(completed) == (1 if tolerance is not None else steps)
            if tolerance is not None:
                assert "stop = tolerance" in summary
            actual = np.loadtxt(candidate)
            np.testing.assert_array_equal(actual[heater], 1.5)
            np.testing.assert_array_equal(actual[[0, -1], :], 0)
            np.testing.assert_array_equal(actual[:, [0, -1]], 0)
            np.testing.assert_allclose(actual, expected, atol=atol, rtol=0)
            values = dict(line.split(" = ") for line in summary.splitlines() if " = " in line and "," not in line)
            assert int(values["heater points"]) == count
            np.testing.assert_allclose(float(values["maximum outside heater"]), expected[~heater].max(),
                                       atol=atol, rtol=0)

    for command in [[exe] for exe, _ in solvers] + [[sys.executable, tools / "heat.py", "--heater"]]:
        result = subprocess.run([*command, "--nx", "4", "--ny", "4", "--dt", "0.01", "--steps", "0"],
                                text=True, capture_output=True, timeout=15)
        assert result.returncode != 0 and "heater" in result.stderr.lower(), result


double, single = sys.argv[1:]
with TemporaryDirectory() as directory:
    check(Path(directory), [(double, 1e-12), (single, 1e-6)])
