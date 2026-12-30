"""Verify the parameters on every rank and coordinated exits on help and errors."""

import re
import subprocess
import sys


def run(*args: str, success: bool = True) -> str:
    result = subprocess.run([*sys.argv[2:], *args], capture_output=True, text=True, timeout=15)
    output = result.stdout + result.stderr
    if (result.returncode == 0) != success:
        raise SystemExit(f"{args} returned {result.returncode}\n{output}")
    return output


def main() -> None:
    count = int(sys.argv[1])
    for nx, ny, dt, steps in [(33, 25, 1.23456789012345e-4, 17), (7, 11, 0.001, 0)]:
        output = run("--steps", str(steps), "--ny", str(ny), f"--dt={dt}", "--nx", str(nx))
        ranks = []
        for line in output.splitlines():
            match = re.fullmatch(r"Rank (\d+) nx=(\d+) ny=(\d+) dt=\s*(\S+) steps=(\d+)", line)
            if not match or (int(match[2]), int(match[3]), float(match[4]), int(match[5])) != (nx, ny, dt, steps):
                raise SystemExit(f"Incorrect parameters for {(nx, ny, dt, steps)}\n{output}")
            ranks.append(int(match[1]))
        if sorted(ranks) != list(range(count)):
            raise SystemExit(f"Expected {count} distinct ranks\n{output}")

    help_text = run("--help")
    if help_text.count("Usage:") != 1 or "--output" in help_text or "Rank " in help_text:
        raise SystemExit(f"Unexpected help\n{help_text}")

    for args in [("--nx", "bad"), ("--dt",), ("--dt", "1e9999"),
                 ("--nx", "33", "--ny", "25", "--dt", "0.1", "--steps", "1")]:
        output = run(*args, success=False)
        if output.count("Error:") != 1 or ("--dt" if "--dt" in args else "--nx") not in output or "Rank " in output:
            raise SystemExit(f"Unexpected diagnostic for {args}\n{output}")


if __name__ == "__main__":
    main()
