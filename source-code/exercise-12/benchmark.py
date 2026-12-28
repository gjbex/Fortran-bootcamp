import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "python"))
from benchmark_stencil import main


if __name__ == "__main__":
    main("ex12", additional=("ex12_array",))
