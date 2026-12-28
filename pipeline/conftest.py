"""pytest bootstrap for the pipeline package.

``tests/test_benchmark.py`` imports the helpers of ``scripts/`` as top-level modules, so
that folder must be importable; it holds manual tools, so nothing is collected from it.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent / "scripts"))
collect_ignore = ["scripts"]


def pytest_configure(config):
    config.addinivalue_line("markers", "integration: needs a running language model")
