"""Check spatial blocking at full and partial tile boundaries against Python."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "source-code" / "python"))
from compare import read_field
from heat import solve


def main(executable):
    # Interior dimensions exclude the two fixed edges in each direction.
    cases = [
        (3, 3, 1),        # one interior point
        (33, 25, 0),      # initial state
        (33, 25, 3),      # smaller than a tile
        (258, 66, 2),     # four complete 128 x 32 tiles
        (259, 66, 5),     # one column left over
        (258, 67, 6),     # one row left over
        (259, 67, 7),     # a single-point corner tile
        (43, 149, 8),     # tall, narrow grid
    ]
    with TemporaryDirectory() as work:
        for nx, ny, steps in cases:
            dt = 0.4 / ((nx - 1)**2 + (ny - 1)**2)
            path = Path(work) / f"{nx}-{ny}-{steps}.txt"
            subprocess.run([executable, "--nx", str(nx), "--ny", str(ny),
                            "--dt", str(dt), "--steps", str(steps), "-o", path],
                           check=True, timeout=15)
            time, field = read_field(path)
            np.testing.assert_allclose(time, steps * dt, rtol=1e-12, atol=0)
            np.testing.assert_allclose(field, solve(nx, ny, dt, steps), rtol=1e-10, atol=1e-12)
            np.testing.assert_array_equal(field[[0, -1], :], 0)
            np.testing.assert_array_equal(field[:, [0, -1]], 0)
    print("All spatial blocking checks passed.")


if __name__ == "__main__":
    main(sys.argv[1])
