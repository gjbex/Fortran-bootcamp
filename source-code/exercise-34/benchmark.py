"""Compare static tile worksharing with one explicit task per tile."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "exercise-12"))
from benchmark_auto import main


if __name__ == "__main__":
    # Include the Exercise 28 grid. A tolerance would select the unblocked path.
    main(comparison=34, previous_id=29, grids=[
        (1025, 1025, 1e-7, 60),
        (2049, 1537, 5e-8, 24),
        (4097, 4097, 1e-8, 12),
    ])
