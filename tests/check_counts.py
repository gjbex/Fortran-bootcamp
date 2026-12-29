"""Check threshold semantics, counter resets and CLI handling for Exercise 31."""

import os
import re
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

exe = Path(sys.argv[1]).resolve()
example = Path(__file__).resolve().parents[1] / "source-code/exercise-13/example.txt"
threads = int(os.environ.get("OMP_NUM_THREADS", "4"))
env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_DYNAMIC="FALSE")


def run(*args, expected=0):
    result = subprocess.run([exe, *args], env=env, capture_output=True, text=True, timeout=15)
    assert result.returncode == expected, result
    return result


assert "--threshold" in run("--help").stdout
assert f"reduction threads = {threads}, above = 2," in run(example).stdout
with TemporaryDirectory() as work:
    path = Path(work) / "field.txt"
    field = np.arange(129*97).reshape(97, 129) % 4 / 4
    np.savetxt(path, field, header="129 97 1e-6 0")
    for limit in (-1, 0, 0.5, 0.75):
        count = np.count_nonzero(field > limit)
        output = run(path, "--threshold", str(limit), "--method", "all", "--repeats", "3").stdout
        assert output.splitlines()[0] == f"reference = {count}"
        rows = re.findall(r"^(\w+) threads = (\d+), above = (\d+),", output, re.MULTILINE)
        assert len(rows) == 9
        for method in ("atomic", "critical", "reduction"):
            assert rows.count((method, str(threads), str(count))) == 3, output

# Test the demonstration only in a single thread. A race need not manifest.
if threads == 1:
    demo = run(example, "--method", "race")
    assert "above = 2," in demo.stdout and "data race" in demo.stderr

for args in ([], ["--threshold"], ["--threshold", "nan"], ["--method", "unknown"],
             ["--repeats", "0"], ["--bad"], [str(example)]):
    run(*([example, *args] if args else []), expected=2)
