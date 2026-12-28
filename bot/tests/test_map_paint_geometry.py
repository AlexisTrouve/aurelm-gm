"""The painting lines up with the grid the app draws.

If a centre drifts, every marker lands beside its terrain. So the port is checked
against the Dart SOURCE (it fails when the app's geometry changes alone) and against the
painter's own pixel lookup.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
import pytest

from bot.map_paint.canvas import MAX_PIXELS, MAX_SIDE, fit_geometry
from bot.map_paint.geometry import GridGeometry

DART = Path(__file__).resolve().parents[2] / "gui/lib/utils/grid_geometry.dart"


def test_the_app_still_uses_the_ported_formulas():
    dart = DART.read_text("utf-8")
    assert "Offset(cellSize * sqrt(3) * (q + (r % 2) * 0.5), cellSize * 1.5 * r)" in dart
    assert "Offset(q * cellSize + cellSize / 2, r * cellSize + cellSize / 2)" in dart
    assert "Size(cellSize * sqrt(3) * (cols + 0.5), cellSize * 1.5 * rows + cellSize * 0.5)" in dart
    assert "Size(cellSize * cols, cellSize * rows)" in dart


def test_centres_and_image_size():
    hexes = GridGeometry("hex", 40, 30, 48.0)
    assert hexes.center(3, 5) == pytest.approx((48 * 3 ** .5 * 3.5, 48 * 7.5))
    assert hexes.image_size() == (round(48 * 3 ** .5 * 40.5), round(48 * 45.5))
    squares = GridGeometry("square", 40, 30, 32.0)
    assert squares.center(3, 5) == (112.0, 176.0)
    assert squares.image_size() == (1280, 960)


@pytest.mark.parametrize("grid", ["hex", "square"])
def test_a_pixel_belongs_to_the_cell_it_is_in(grid):
    geo = GridGeometry(grid, 12, 9, 24.0)
    q, r = np.meshgrid(np.arange(12), np.arange(9))
    centres = np.array([[geo.center(a, b) for a in range(12)] for b in range(9)])
    for dx, dy in ((0, 0), (.3, .2), (-.25, -.3)):
        got = geo.cell_at(centres[..., 0] + dx * 24, centres[..., 1] + dy * 24)
        assert (got[0] == q).all() and (got[1] == r).all()


@pytest.mark.parametrize("cols,rows", [(40, 30), (400, 300), (1625, 812), (4000, 2), (1, 1)])
@pytest.mark.parametrize("grid", ["hex", "square"])
def test_the_image_stays_bounded_and_keeps_the_grid_proportions(grid, cols, rows):
    geo, _ = fit_geometry(grid, cols, rows)
    w, h = geo.image_size()
    assert w * h <= MAX_PIXELS and max(w, h) <= MAX_SIDE
    exact = GridGeometry(grid, cols, rows, 1000.0).image_size()
    # Within the rounding to whole pixels.
    assert abs(w - h * exact[0] / exact[1]) <= .5 + .5 * exact[0] / exact[1] + 1e-6
