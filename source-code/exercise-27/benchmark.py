"""Compare the fused stencil with and without explicit SIMD at equal thread counts."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "exercise-12"))
from benchmark_auto import main


if __name__ == "__main__":
    # Keep the check active on every update without reaching convergence.
    main(comparison=27, tolerance=1e-12)
