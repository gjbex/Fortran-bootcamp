"""Compare a Fortran solver with the Python CLI on several grids and check failures."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

tools = Path(__file__).resolve().parents[1] / "source-code" / "python"
executable = sys.argv[1]


def check(work: Path) -> None:
    def run(*args: str, expected: int = 0) -> str:
        result = subprocess.run([executable, *args], cwd=work, capture_output=True, text=True, timeout=15)
        if result.returncode != expected:
            raise AssertionError(f"{args}: exit {result.returncode}, stderr={result.stderr}")
        return result.stderr if expected else result.stdout

    assert "--steps" in run("--help")
    default = ["--nx", "33", "--ny", "25", "--dt", "0.0001", "--steps", "100"]
    summary = run(*default)
    assert "time =" in summary and "maximum =" in summary
    assert not list(work.iterdir())

    for nx, ny, dt, steps in [(3, 3, 0.0625, 1), (17, 41, 2e-4, 7), (29, 9, 1e-5, 0), (33, 25, 1e-4, 100)]:
        options = ["--steps", str(steps), "--ny", str(ny), f"--dt={dt:e}", "--nx", str(nx)]
        output = work / f"field {nx}.txt"
        run("--output" if steps else "-o", str(output), *options)
        subprocess.run([sys.executable, tools / "heat.py", *options, "-o", "reference.txt"],
                       cwd=work, check=True)
        with output.open() as stream:
            marker, x, y, interval, count = stream.readline().split()
        assert (marker, int(x), int(y), float(interval), int(count)) == ("#", nx, ny, dt, steps)
        np.testing.assert_allclose(np.loadtxt(output), np.loadtxt(work / "reference.txt"),
                                   atol=1e-12, rtol=1e-10)

    for option in ("--nx", "--ny", "--steps", "--dt"):
        index = default.index(option)
        assert option in run(*default[:index], *default[index+2:], expected=2)
    for option, value in [("--nx", "2"), ("--ny", "3.5"), ("--steps", "-1"),
                          ("--dt", "0"), ("--dt", "0.001"), ("--dt", "NaN"),
                          ("--dt", "1e9999"), ("--dt", "1,2"), ("--unknown", "4")]:
        assert option in run(*default, option, value, "-o", "invalid.txt", expected=2)
    assert "--dt" in run(*default, "--dt", expected=2)
    assert not (work / "invalid.txt").exists()


with TemporaryDirectory(dir=".") as directory:
    check(Path(directory).resolve())
