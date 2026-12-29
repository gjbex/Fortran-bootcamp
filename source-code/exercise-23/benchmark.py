"""Use the Exercise 22 grids, correctness checks and placement for both OpenMP versions."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "exercise-12"))
from benchmark_auto import main


if __name__ == "__main__":
    main(comparison=23)
