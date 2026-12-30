"""Compare MPI snapshots with the reference initial field, including the edges."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from compare import read_field
from heat import solve


def run(nx: int, ny: int, dt: float, *options: str, error: str = "") -> None:
    args = ["--nx", str(nx), "--ny", str(ny), "--dt", str(dt), "--steps", "0", *options]
    result = subprocess.run([*sys.argv[2:], *args], capture_output=True, text=True, timeout=15)
    if error:
        if result.returncode == 0 or result.stderr.count(error) != 1:
            raise SystemExit(f"Expected one diagnostic containing {error!r}\n{result.stderr}")
    elif result.returncode:
        raise SystemExit(f"Launch failed for {args}\n{result.stdout}{result.stderr}")


def check(work: Path, count: int) -> None:
    for nx, ny in [(3, count + 2), (17, 3 * count + 2), (9, 3 * count + 1), (11, 2 * count + 3)]:
        dt = 1e-5
        path = work / f"plate {nx} by {ny}.txt"
        run(nx, ny, dt, "-o", str(path))
        with path.open() as stream:
            marker, width, height, interval, steps = stream.readline().split()
        if (marker, int(width), int(height), float(interval), int(steps)) != ("#", nx, ny, dt, 0):
            raise SystemExit(f"Incorrect header in {path}")
        _, field = read_field(path)
        np.testing.assert_allclose(field, solve(nx, ny, dt, 0), atol=1e-12, rtol=1e-10)
        np.testing.assert_array_equal(field[[0, -1], :], 0)
        np.testing.assert_array_equal(field[:, [0, -1]], 0)

    run(9, count + 2, 1e-5, error="supply --output")
    run(9, count + 2, 1e-5, "--output", str(work / "missing" / "plate.txt"), error="Cannot write snapshot")


if __name__ == "__main__":
    with TemporaryDirectory(dir=".") as directory:
        check(Path(directory).resolve(), int(sys.argv[1]))
