"""Verify that the two generic calls preserve metadata and round only the single field."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from heat import solve


with TemporaryDirectory() as directory:
    source, double, single = (Path(directory) / name for name in ("input.txt", "double.txt", "single.txt"))
    field = solve(33, 25, 0.0001, 100)
    np.savetxt(source, field, header="33 25 0.0001 100", fmt="%.17g")
    subprocess.run([sys.argv[1], source, double, single], check=True, timeout=15)
    for path, expected in [(double, field), (single, field.astype(np.float32))]:
        with path.open() as stream:
            marker, nx, ny, dt, steps = stream.readline().split()
        assert (marker, int(nx), int(ny), float(dt), int(steps)) == ("#", 33, 25, 0.0001, 100)
        # Both formats write enough decimal digits to recover each stored value exactly.
        np.testing.assert_array_equal(np.loadtxt(path), expected)
