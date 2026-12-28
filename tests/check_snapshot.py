"""Run one compiled Fortran test in a fresh directory and check its output."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

TOOLS = Path(__file__).resolve().parents[1] / "source-code" / "python"
sys.path.insert(0, str(TOOLS))
from compare import read_field


def check_field(executable: str, work: Path, filename: str, steps: int, *args: str) -> None:
    subprocess.run([executable, *args], cwd=work, check=True)
    snapshot = work / filename
    with snapshot.open() as stream:
        header = stream.readline().split()
    np.testing.assert_equal(int(header[-1]), steps)
    time, field = read_field(snapshot)
    np.testing.assert_equal(time, steps * 0.0001)
    np.testing.assert_equal(field.shape, (25, 33))
    np.testing.assert_array_equal(field[[0, -1], :], 0)
    np.testing.assert_array_equal(field[:, [0, -1]], 0)
    subprocess.run([
        sys.executable, TOOLS / "heat.py", "--nx", "33", "--ny", "25",
        "--dt", "0.0001", "--steps", str(steps), "-o", "reference.txt",
    ], cwd=work, check=True)
    subprocess.run([
        sys.executable, TOOLS / "compare.py", "reference.txt", filename,
    ], cwd=work, check=True)


def check_validation(executable: str, work: Path) -> None:
    subprocess.run([executable], cwd=work, check=True)
    time, field = read_field(work / "valid.txt")
    expected = np.zeros((3, 4))
    expected[1, 1] = 0.75
    np.testing.assert_equal(time, 0.01)
    np.testing.assert_array_equal(field, expected)


def check_failure(executable: str, work: Path) -> None:
    (work / "initial.txt").mkdir()
    result = subprocess.run([executable], cwd=work, stderr=subprocess.PIPE, text=True)
    if result.returncode == 0 or 'initial.txt": open failed' not in result.stderr:
        raise AssertionError(f"Expected an open failure, got {result.returncode}: {result.stderr}")


if __name__ == "__main__":
    checks = {
        "initial": lambda exe, path: check_field(exe, path, "initial.txt", 0),
        "step": lambda exe, path: check_field(exe, path, "step-01.txt", 1),
        "advance": lambda exe, path: check_field(exe, path, "final.txt", int(sys.argv[3]), sys.argv[3]),
        "validation": check_validation,
        "failure": check_failure,
    }
    with TemporaryDirectory(dir=".") as work:
        checks[sys.argv[1]](sys.argv[2], Path(work))
