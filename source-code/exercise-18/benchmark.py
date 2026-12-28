"""Time full text and stream checkpoint calls, including a read immediately after writing."""

import argparse
import subprocess
import sys
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory


def measure(exe, bits, nx, ny, repeats, folder):
    paths = [folder / "field.txt", folder / "field.bin"]
    samples = {path: [] for path in paths}
    for trial in range(repeats + 1):
        for path in paths if trial % 2 == 0 else reversed(paths):
            args = [exe, "--nx", str(nx), "--ny", str(ny), "--dt", "1e-7", "--steps", "1", "-o", path]
            width, write, read = subprocess.check_output(args, text=True).split()
            if int(width) != bits:
                raise ValueError(f"{exe} reported {width} bits")
            if trial:
                samples[path].append((float(write), float(read)))

    print(f"\n{nx} x {ny}, {bits} bits, exact round trips")
    print("Format   Bytes        Operation  Median ms    Min ms    Max ms    MiB/s")
    for path in paths:
        size = path.stat().st_size
        for label, times in zip(("write", "read"), zip(*samples[path])):
            mid = median(times)
            print(f"{path.suffix:<8} {size:10d}   {label:<8} {mid*1000:10.3f} "
                  f"{min(times)*1000:9.3f} {max(times)*1000:9.3f} {size / 2**20 / mid:9.1f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--solution", action="store_true", help="use the supplied solution")
    parser.add_argument("--repeats", type=int, default=6, help="measured rounds per grid and precision")
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("--repeats must be positive")
    base = "ex18_solution" if args.solution else "ex18"
    folder = Path(__file__).resolve().parents[2] / "build" / "release" / "bin"
    suffix = ".exe" if sys.platform == "win32" else ""
    print(f"One warm-up and {args.repeats} measured rounds. Times include validation and close.")
    with TemporaryDirectory(dir=".") as work:
        for bits, name in [(64, base), (32, base + "_single")]:
            exe = folder / (name + "_timer" + suffix)
            if not exe.is_file():
                parser.error(f"Build release target {exe.stem} first")
            for nx, ny in [(129, 97), (513, 385), (1025, 769)]:
                measure(exe, bits, nx, ny, args.repeats, Path(work))


if __name__ == "__main__":
    main()
