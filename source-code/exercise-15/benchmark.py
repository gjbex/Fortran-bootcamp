"""Compare single and double precision at equal step counts."""

import argparse
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "source-code" / "python"))
from benchmark_stencil import check_fields, measure


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--solution", action="store_true", help="time the supplied solutions")
    parser.add_argument("--repeats", type=int, default=6, help="measured rounds per grid")
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    base = "ex15_solution" if args.solution else "ex15"
    suffix = ".exe" if sys.platform == "win32" else ""
    programs = [root / "build" / "release" / "bin" / (name + suffix)
                for name in (base, base + "_single")]
    for program, bits in zip(programs, (64, 32)):
        if not program.is_file():
            parser.error(f"Build the release target {program.stem} first")
        probe = [program, "--nx", "3", "--ny", "3", "--dt", "0.01", "--steps", "0"]
        if f"field_bits = {bits}," not in subprocess.check_output(probe, text=True):
            parser.error(f"{program.stem} must use a {bits}-bit field. Check wp and rebuild.")
    check_fields(programs[:1])
    check_fields(programs[1:], atol=1e-6, rtol=0)
    print(f"Python field checks passed. One warm-up, {args.repeats} measured rounds per grid.")
    for nx, ny, dt, steps in [(129, 97, 1e-5, 1000), (1025, 1025, 1e-7, 20), (2049, 1537, 5e-8, 8)]:
        measure(programs, nx, ny, dt, steps, args.repeats, atol=1e-5, rtol=0)


if __name__ == "__main__":
    main()
