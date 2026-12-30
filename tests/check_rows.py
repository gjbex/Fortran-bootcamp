"""Check row ownership and initial temperature sums against the Python plate."""

import re
import subprocess
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from heat import solve


def run(nx: int, ny: int, steps: int = 0, error: str = "") -> str:
    args = ["--nx", str(nx), "--ny", str(ny), "--dt", "1e-5", "--steps", str(steps)]
    result = subprocess.run([*sys.argv[2:], *args], capture_output=True, text=True, timeout=15)
    if error:
        if result.returncode == 0 or result.stderr.count(error) != 1 or "Rank " in result.stdout:
            raise SystemExit(f"Expected {error!r} for {args}\n{result.stdout}{result.stderr}")
    elif result.returncode:
        raise SystemExit(f"Launch failed for {args}\n{result.stdout}{result.stderr}")
    return result.stdout


def check(count: int, nx: int, ny: int) -> None:
    field = solve(nx, ny, 1e-5, 0)
    blocks = np.array_split(np.arange(2, ny), count)
    output = run(nx, ny)
    seen = set()
    for line in output.splitlines():
        match = re.fullmatch(r"Rank (\d+) first=(\d+) last=(\d+) rows=(\d+) sum=\s*(\S+)", line)
        if not match:
            raise SystemExit(f"Unexpected output: {line}")
        rank, first, last, rows = map(int, match.groups()[:4])
        if rank >= count or rank in seen:
            raise SystemExit(f"Duplicate or unexpected rank {rank}\n{output}")
        seen.add(rank)
        block = blocks[rank]
        if (first, last, rows) != (block[0], block[-1], len(block)):
            raise SystemExit(f"Rank {rank} should own rows {block}\n{output}")
        expected = field[block - 1, :].sum()
        np.testing.assert_allclose(float(match[5]), expected, rtol=1e-12, atol=1e-14,
                                   err_msg=f"Rank {rank}, grid {nx} by {ny}")
    if len(seen) != count:
        raise SystemExit(f"Expected {count} reports\n{output}")


if __name__ == "__main__":
    nprocs = int(sys.argv[1])
    check(nprocs, 3, nprocs + 2)
    check(nprocs, 17, 3 * nprocs + 2)
    check(nprocs, 9, 3 * nprocs + 1)
    check(nprocs, 11, 2 * nprocs + 3)
    run(9, nprocs + 2, steps=1, error="use --steps 0")
    if nprocs > 1:
        run(9, nprocs + 1, error="more processes than interior rows")
