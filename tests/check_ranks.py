"""Check process identities independently of the launcher's output order."""

import re
import subprocess
import sys


def main() -> None:
    expected = int(sys.argv[1])
    run = subprocess.run(sys.argv[2:], stdout=subprocess.PIPE, text=True, check=True)
    ranks = []
    for line in run.stdout.splitlines():
        match = re.fullmatch(r"Rank (\d+) of (\d+) on (\S.*)", line)
        if not match or int(match[2]) != expected:
            raise SystemExit(f"Unexpected output for {expected} processes: {line!r}")
        ranks.append(int(match[1]))
    if sorted(ranks) != list(range(expected)):
        raise SystemExit(f"Expected one report per rank for {expected} processes, got {ranks}")


if __name__ == "__main__":
    main()
