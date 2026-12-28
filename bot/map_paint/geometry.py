"""Where a map cell sits on the painted background, in pixels.

WHY a port of the app's formulas: the app draws its grid with
`gui/lib/utils/grid_geometry.dart` and stretches the background over that grid's
canvas. A painting lines up only if it uses EXACTLY the same formulas
(`test_map_paint_geometry.py` checks them against the Dart source).

- hex: pointy-top, odd-r offset. Centre x = size*sqrt(3)*(q + (r%2)*0.5), y = size*1.5*r,
  so cell (0, 0) is centred on the canvas corner.
- square: centre ((q + 0.5)*size, (r + 0.5)*size).
"""
from __future__ import annotations

import math
from dataclasses import dataclass

import numpy as np

SQRT3 = math.sqrt(3.0)
# The app sizes the canvas with this literal, not sqrt(3).
_CANVAS_SQRT3 = 1.732


@dataclass(frozen=True)
class GridGeometry:
    """One map grid at one cell size (hex outer radius / square side, in px)."""

    grid_type: str  # 'hex' | 'square' (map_maps.grid_type)
    cols: int
    rows: int
    size: float

    def image_size(self) -> tuple[int, int]:
        """(width, height) of the background: the app's canvas at this cell size."""
        s = self.size
        if self.grid_type == "hex":
            w, h = s * _CANVAS_SQRT3 * (self.cols + 0.5), s * 1.5 * self.rows + s * 0.5
        else:
            w, h = s * self.cols, s * self.rows
        return max(1, round(w)), max(1, round(h))

    def center(self, q: int, r: int) -> tuple[float, float]:
        s = self.size
        if self.grid_type == "hex":
            return s * SQRT3 * (q + (r % 2) * 0.5), s * 1.5 * r
        return (q + 0.5) * s, (r + 0.5) * s

    def cell_at(self, x: np.ndarray, y: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        """Cell (q, r) under every pixel, clamped into the grid.

        Hex: the centre formula inverted through cube rounding, i.e. the nearest centre.
        """
        s = self.size
        if self.grid_type == "square":
            q = np.floor(x / s).astype(np.int32)
            r = np.floor(y / s).astype(np.int32)
        else:
            cx = (SQRT3 / 3.0 * x - y / 3.0) / s
            cz = (2.0 / 3.0 * y) / s
            cy = -cx - cz
            rx, ry, rz = np.round(cx), np.round(cy), np.round(cz)
            dx, dy, dz = np.abs(rx - cx), np.abs(ry - cy), np.abs(rz - cz)
            fix_x = (dx > dy) & (dx > dz)
            fix_z = ~fix_x & (dz >= dy)
            rx = np.where(fix_x, -ry - rz, rx)
            rz = np.where(fix_z, -rx - ry, rz)
            r = rz.astype(np.int32)
            q = (rx + (r - (r & 1)) // 2).astype(np.int32)
        return np.clip(q, 0, self.cols - 1), np.clip(r, 0, self.rows - 1)
