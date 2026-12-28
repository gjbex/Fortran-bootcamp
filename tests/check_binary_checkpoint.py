"""Verify the native stream layout, precision checks and exact continuation."""

import struct
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from heat import solve


header = struct.Struct("=8siiiidi")  # Native byte order, fixed widths, no padding.


def check(exe, bits, work):
    def run(*options, error=None):
        result = subprocess.run([exe, *options], cwd=work, text=True, capture_output=True, timeout=15)
        if error is None:
            assert result.returncode == 0, (options, result.stderr)
        else:
            assert result.returncode != 0 and error in result.stderr, (options, result.stderr)

    grid = ["--nx", "33", "--ny", "25", "--dt", "0.0001"]
    run(*grid, "--steps", "100", "-o", "full.txt")
    run(*grid, "--steps", "55", "--checkpoint", "state.bin", "--checkpoint-interval", "20")
    state = work / "state.bin"
    data = state.read_bytes()
    metadata = (b"HEAT2DCK", 1, bits, 33, 25, 0.0001, 40)
    assert header.unpack_from(data) == metadata
    dtype = np.float32 if bits == 32 else np.float64
    field = np.frombuffer(data, dtype=dtype, offset=header.size).reshape(25, 33)
    np.testing.assert_allclose(field, solve(33, 25, 0.0001, 40), atol=1e-6 if bits == 32 else 1e-12, rtol=0)

    run("--restart", "state.bin", "--steps", "100", "-o", "resumed.txt")
    assert (work / "full.txt").read_bytes() == (work / "resumed.txt").read_bytes()
    run("--restart", "state.bin", "--steps", "40", "-o", "same.txt")
    np.testing.assert_array_equal(np.loadtxt(work / "same.txt"), field)
    run("--restart", "state.bin", "--steps", "39", error="below the saved step count")
    run("--restart", "full.txt", "--steps", "100", error="binary heat checkpoint")
    run("--restart", "missing.bin", "--steps", "100", error="open failed")

    for index, value, diagnostic in [(0, b"BADMAGIC", "binary heat checkpoint"), (1, 2, "version"),
                                     (2, 96 - bits, "precision"), (3, 2, "three points"),
                                     (5, 1.0, "stability"), (6, -1, "negative step")]:
        changed = list(metadata)
        changed[index] = value
        state.write_bytes(header.pack(*changed) + data[header.size:])
        run("--restart", "state.bin", "--steps", "100", error=diagnostic)
    for invalid, diagnostic in [(data[:12], "header read"), (data[:-1], "length"),
                                (data + b"x", "length"),
                                (data[:-dtype().itemsize] + dtype(np.nan).tobytes(), "non-finite")]:
        state.write_bytes(invalid)
        run("--restart", "state.bin", "--steps", "100", error=diagnostic)


double, single = sys.argv[1:]
for program, width in [(double, 64), (single, 32)]:
    with TemporaryDirectory() as directory:
        check(Path(program).resolve(), width, Path(directory))
