"""Rivers: rebuilt from the catchment of the cells, then drawn as smooth lines."""
from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageDraw

from .cells import MapCells
from .geometry import GridGeometry
from .raster import Noise

Cell = tuple[int, int]
Point = tuple[float, float]


def _neighbours(m: MapCells, q: int, r: int) -> list[Cell]:
    """The 8 cells around in (q, r) INDEX space, even on a hex grid: worlds compute
    their flow on a square raster, so hex adjacency would cut the diagonal steps."""
    return [(q + i, r + j) for i in (-1, 0, 1) for j in (-1, 0, 1)
            if (i or j) and 0 <= q + i < m.cols and 0 <= r + j < m.rows]


def river_chains(m: MapCells) -> list[list[Cell]]:
    """Downstream cell chains, from each source to its mouth.

    The base stores no direction, only the catchment: a river flows to its neighbour
    with the largest catchment above its own, else into the water next to it.
    """
    down: dict[Cell, Cell] = {}
    for r, q in zip(*(v.tolist() for v in np.nonzero(m.catchment))):
        near = _neighbours(m, q, r)
        rivers = [c for c in near if m.catchment[c[1], c[0]] > m.catchment[r, q]]
        waters = [c for c in near if m.water[c[1], c[0]]]
        if rivers:
            down[q, r] = max(rivers, key=lambda c: m.catchment[c[1], c[0]])
        elif waters:
            down[q, r] = max(waters, key=lambda c: m.depth[c[1], c[0]])
    chains = []
    for source in sorted(down.keys() - set(down.values())):
        chain = [source]
        while chain[-1] in down:  # the catchment only grows: no loop is possible
            chain.append(down[chain[-1]])
        chains.append(chain)
    return chains


def _smooth(points: list[Point], rounds: int = 4) -> list[Point]:
    """Corner cutting. The ends stay in place, so a river still reaches the coast."""
    for _ in range(rounds):
        out = [points[0]]
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            out += [(.75 * x0 + .25 * x1, .75 * y0 + .25 * y1),
                    (.25 * x0 + .75 * x1, .25 * y0 + .75 * y1)]
        points = out + [points[-1]]
    return points


def river_mask(m: MapCells, geo: GridGeometry, unit: float, noise: Noise) -> np.ndarray:
    """River coverage of every pixel, 0-1. `unit` is the size of a cell in pixels."""
    w, h = geo.image_size()
    if not m.catchment.any():
        return np.zeros((h, w), np.float32)
    ss = 2  # drawn twice as large, then reduced: soft edges
    image = Image.new("L", (w * ss, h * ss), 0)
    draw = ImageDraw.Draw(image)
    for chain in river_chains(m):
        points: list[Point] = []
        for q, r in chain:
            # Each cell owns its bends, whatever river runs through it: rivers that meet
            # share one bed, and a new river moves no other.
            d = noise.rng("river", q, r).uniform(-1, 1, 3)
            x, y = geo.center(q, r)
            if m.water[r, q]:
                # The mouth is just past the shared edge, not in the middle of the sea.
                px, py = points[-1]
                x, y = px + .65 * (x - px), py + .65 * (y - py)
            else:
                x, y = x + d[0] * .22 * unit, y + d[1] * .22 * unit
            if points:
                px, py = points[-1]
                points.append(((px + x) / 2 - (y - py) * .28 * d[2],
                               (py + y) / 2 + (x - px) * .28 * d[2]))
            points.append((x, y))
        if len(points) < 2:
            continue
        line = _smooth(points)
        last = len(chain) - 1
        for i, ((x0, y0), (x1, y1)) in enumerate(zip(line, line[1:])):
            # Width follows the catchment of the cell the line is crossing.
            q, r = chain[min(last, round(i / len(line) * last))]
            q, r = (q, r) if not m.water[r, q] else chain[last - 1]
            width = unit * (.06 + .09 * math.log10(m.catchment[r, q] / 1e5 + 1)) * ss
            draw.line([(x0 * ss, y0 * ss), (x1 * ss, y1 * ss)], fill=255,
                      width=max(1, round(width)))
            rad = width / 2  # round joints: no notch between two segments
            draw.ellipse([x1 * ss - rad, y1 * ss - rad, x1 * ss + rad, y1 * ss + rad], fill=255)
    return np.asarray(image.resize((w, h), Image.LANCZOS), np.float32) / 255
