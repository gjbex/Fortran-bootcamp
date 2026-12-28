"""Check working precision, field accuracy and the effect of rounding on stopping."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from heat import solve


def run(program, path, nx, ny, dt, steps, *extra):
    args = [program, "--nx", str(nx), "--ny", str(ny), "--dt", str(dt),
            "--steps", str(steps), "-o", str(path), *extra]
    summary = subprocess.check_output(args, timeout=15, text=True)
    with path.open() as stream:
        marker, x, y, interval, count = stream.readline().split()
    assert (marker, int(x), int(y), float(interval)) == ("#", nx, ny, dt)
    return summary, int(count), np.loadtxt(path)


def check(program, bits, work):
    path = work / f"{bits}.txt"
    for steps in (0, 1, 100):
        options = (33, 25, 1e-4, steps)
        summary, count, field = run(program, path, *options)
        assert f"field_bits = {bits}," in summary, summary
        assert count == steps and "elapsed_seconds" in summary
        np.testing.assert_allclose(field, solve(*options), atol=1e-6 if bits == 32 else 1e-12, rtol=0)
        if bits == 32:
            np.testing.assert_array_equal(field, field.astype(np.float32))

    summary, count, field = run(program, path, 3, 3, 1/32, 10, "--tolerance", "4")
    assert count == 3 and "stop = tolerance" in summary, summary
    assert field[1, 1] == 0.125

    summary, count, field = run(program, path, 3, 3, 1e-9, 10, "--tolerance", "1")
    if bits == 32:
        assert count == 1 and "stop = tolerance" in summary and field[1, 1] == 1
    else:
        assert count == 10 and "stop = step limit" in summary and field[1, 1] < 1


double, single = sys.argv[1:]
with TemporaryDirectory() as directory:
    check(double, 64, Path(directory))
    check(single, 32, Path(directory))
