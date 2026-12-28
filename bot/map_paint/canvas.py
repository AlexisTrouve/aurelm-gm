"""The pixels of one painting: its size, and which cell each pixel belongs to."""
from __future__ import annotations

import math

import numpy as np

from .cells import MapCells
from .geometry import GridGeometry
from .raster import Noise, blur, smoothstep

HEX_AREA = 1.5 * math.sqrt(3.0)  # of a hexagon of radius 1

CELL_UNIT = 48.0          # best quality: one cell unit, in pixels
MAX_PIXELS = 8_000_000    # bounds the memory and the time of a painting
MAX_SIDE = 8192           # what every graphics card can show as one image
# Drawings stop shrinking here: on a huge map one tree stands for several cells, rather
# than millions of three-pixel trees.
MIN_STYLE_UNIT = 14.0


def fit_geometry(grid_type: str, cols: int, rows: int) -> tuple[GridGeometry, float]:
    """The grid at the largest allowed size, and its cell unit.

    The unit is the radius of a hexagon as large as the cell: a square cell and a hex
    cell of one unit hold the same drawings.
    """
    def at(unit: float) -> GridGeometry:
        size = unit if grid_type == "hex" else unit * math.sqrt(HEX_AREA)
        return GridGeometry(grid_type, cols, rows, size)

    unit = CELL_UNIT
    while True:
        geo = at(unit)
        w, h = geo.image_size()
        if w * h <= MAX_PIXELS and max(w, h) <= MAX_SIDE:
            return geo, unit
        unit *= min(math.sqrt(MAX_PIXELS / (w * h)), MAX_SIDE / max(w, h)) * 0.999


class Canvas:
    """Everything the painting steps share."""

    def __init__(self, cells: MapCells):
        self.cells = cells
        self.geo, self.unit = fit_geometry(cells.grid_type, cells.cols, cells.rows)
        self.style = max(self.unit, MIN_STYLE_UNIT)
        self.w, self.h = self.geo.image_size()
        self.noise = Noise(cells.seed, self.h, self.w)
        self._place_cells()

    def _place_cells(self) -> None:
        """Cells with organic borders: each pixel looks its cell up a little beside
        itself (about 0.3 cell), so a cell keeps the bulk of its own ground."""
        c, nz = self.unit, self.noise
        ys, xs = np.mgrid[0:self.h, 0:self.w].astype(np.float32)
        dx = nz.fbm("warp-x", 1.6 * c, 3) * .85 * c + nz.fbm("fray-x", .35 * c, 2) * .28 * c
        dy = nz.fbm("warp-y", 1.6 * c, 3) * .85 * c + nz.fbm("fray-y", .35 * c, 2) * .28 * c
        self.q, self.r = self.geo.cell_at(xs + .5 + dx, ys + .5 + dy)
        self.on_land = self.of(~self.cells.water).astype(np.float32)
        coast = blur(self.on_land, .3 * c) + nz.fbm("coast", .7 * c, 4) * .10
        # 0-1, soft over a few pixels: the coastline.
        self.land = smoothstep(.47, .53, coast)

    def of(self, per_cell: np.ndarray) -> np.ndarray:
        """A per-cell array, spread over the pixels."""
        return per_cell[self.r, self.q]
