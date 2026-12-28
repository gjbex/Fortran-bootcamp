"""Check periodic snapshots and exact continuation with one solver executable."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from heat import solve


def check(executable, work):
    def run(*args, error=None):
        result = subprocess.run([executable, *args], cwd=work, timeout=15, text=True, capture_output=True)
        if error is None:
            assert result.returncode == 0, (args, result.stderr)
        else:
            assert result.returncode != 0 and error in result.stderr, (args, result.stderr)
        return result.stdout

    grid = ["--nx", "33", "--ny", "25", "--dt", "0.0001"]
    save = ["--checkpoint", "state.txt", "--checkpoint-interval", "20"]
    resume = ["--restart", "state.txt"]
    state = work / "state.txt"
    assert "--restart" in run("--help")
    run(*grid, "--steps", "0", *save)
    assert not state.exists()
    run(*grid, "--steps", "100", "-o", "full.txt")
    run(*grid, "--steps", "55", *save, "-o", "final.txt")
    for path, steps in [(state, 40), (work / "final.txt", 55), (work / "full.txt", 100)]:
        with path.open() as stream:
            marker, nx, ny, dt, count = stream.readline().split()
        assert (marker, int(nx), int(ny), float(dt), int(count)) == ("#", 33, 25, 0.0001, steps)
        np.testing.assert_allclose(np.loadtxt(path), solve(33, 25, 0.0001, steps), atol=1e-6, rtol=0)

    run(*resume, "--steps", "40", "-o", "same.txt")
    assert state.read_bytes() == (work / "same.txt").read_bytes()
    run(*resume, "--steps", "39", error="below the saved step count")
    run(*resume, "--steps", "100", "-o", "resumed.txt", "--checkpoint-interval=33", "--checkpoint", "next.txt")
    assert (work / "full.txt").read_bytes() == (work / "resumed.txt").read_bytes()
    run(*grid, "--steps", "99", "-o", "expected.txt")
    assert (work / "next.txt").read_bytes() == (work / "expected.txt").read_bytes()

    # A custom field catches a solver that simply recomputes from the initial condition.
    state.write_text("# 3 3 0.03125 7\n0 0 0\n0 0.25 0\n0 0 0\n")
    summary = run(*resume, "--steps", "10", "--tolerance", "4", *save[:-1], "2", "-o", "early.txt")
    assert "steps = 8, stop = tolerance" in summary
    assert np.loadtxt(state)[1, 1] == 0.125
    assert state.read_bytes() == (work / "early.txt").read_bytes()

    run(*resume, "--steps", "10", "--dt", "0.01", error="--restart")
    run(*grid, "--steps", "10", "--checkpoint", "file", error="--checkpoint-interval")
    run(*grid, "--steps", "10", "--checkpoint-interval", "2", error="--checkpoint")
    run(*grid, "--steps", "10", *save[:-1], "0", error="positive")
    run(*grid, "--steps", "10", *save, "-o", "state.txt", error="different")
    run("--restart", "missing.txt", "--steps", "10", error="open failed")
    state.write_text("# 3 3 0.03125 7\n0 0 0\n")
    run(*resume, "--steps", "10", error="read_snapshot")


with TemporaryDirectory() as directory:
    check(Path(sys.argv[1]).resolve(), Path(directory))
