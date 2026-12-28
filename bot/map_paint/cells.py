"""The cells of one map, as the dense arrays the painter works on."""
from __future__ import annotations

import collections
from dataclasses import dataclass

import numpy as np

from . import rules
from .facts import CellFacts, MapFacts

# Altitude given to a cell drawn by hand, which has a terrain but no altitude.
_HAND_ALTITUDE = {"mountain": 2600.0, "hill": 600.0}
_SHORE_DEPTH = 3


@dataclass
class MapCells:
    """One map. Every array is indexed [r, q]."""

    grid_type: str
    cols: int
    rows: int
    seed: int
    ground: np.ndarray      # str: role of the ground texture (land cells)
    plants: np.ndarray      # str: role of the vegetation drawings, '' = none
    cover: np.ndarray       # 0-1: density of that vegetation
    water: np.ndarray       # bool: sea or lake
    frozen: np.ndarray      # bool: water under ice
    warmth: np.ndarray      # 0-1: turquoise and sand of a shore, 0 in the cold
    depth: np.ndarray       # m of water
    altitude: np.ndarray    # m, 0 on water
    mountain: np.ndarray    # '', 'low', 'peak' or 'snow'
    hills: np.ndarray       # bool
    catchment: np.ndarray   # km² drained by the river of the cell, 0 = no river


def lay_out(facts: MapFacts) -> MapCells:
    """The arrays of one map. A cell absent from the base is a plain, as in the editor."""
    shape = (facts.rows, facts.cols)
    m = MapCells(
        grid_type=facts.grid_type, cols=facts.cols, rows=facts.rows, seed=facts.seed,
        ground=np.full(shape, "grass", "U16"), plants=np.full(shape, "", "U16"),
        cover=np.zeros(shape, np.float32), water=np.zeros(shape, bool),
        frozen=np.zeros(shape, bool), warmth=np.ones(shape, np.float32),
        depth=np.zeros(shape, np.float32), altitude=np.full(shape, 100.0, np.float32),
        mountain=np.full(shape, "", "U16"), hills=np.zeros(shape, bool),
        catchment=np.zeros(shape, np.float32))
    land = {(c.q, c.r): c for c in facts.cells if not (c.sea or c.lake)}
    for c in facts.cells:
        at, t = (c.r, c.q), c.temperature
        if t is not None:
            m.warmth[at] = np.clip((t + 4.0) / 16.0, 0.0, 1.0)
        if (c.q, c.r) in land:
            _lay_land(m, land, c)
            continue
        m.water[at] = True
        m.altitude[at] = 0.0
        m.frozen[at] = rules.is_frozen(t, c.sea)
        sea_depth = 200.0 if c.elevation is None else max(0.0, -c.elevation)
        m.depth[at] = sea_depth if c.sea else c.lake_depth
    _raise_mountains(m, land)
    return m


def _lay_land(m: MapCells, land: dict[tuple[int, int], CellFacts], c: CellFacts) -> None:
    at = c.r, c.q
    e = c.elevation
    if e is None:
        e = next((v for k, v in _HAND_ALTITUDE.items() if k in c.terrain), 100.0)
    m.altitude[at] = max(0.0, e)
    m.hills[at] = "hill" in c.terrain or "hill" in c.biome
    m.catchment[at] = c.catchment
    kind = (c.biome, c.terrain)
    if rules.is_shore(*kind):
        kind = _inland(land, c.q, c.r) or kind
    m.ground[at] = rules.ground_of(*kind, c.temperature)
    m.plants[at], m.cover[at] = rules.plants_of(*kind, str(m.ground[at]), c.temperature)


def _inland(land: dict[tuple[int, int], CellFacts], q: int, r: int) -> tuple[str, str] | None:
    """A shore is a line, not a region: its cell takes the land behind it, looked for a
    little further when the shore is several cells deep."""
    for reach in range(1, _SHORE_DEPTH + 1):
        span = range(-reach, reach + 1)
        around = [land[q + i, r + j] for j in span for i in span if (q + i, r + j) in land]
        near = [(c.biome, c.terrain) for c in around if not rules.is_shore(c.biome, c.terrain)]
        if near:
            return collections.Counter(near).most_common(1)[0][0]
    return None


def _raise_mountains(m: MapCells, land: dict[tuple[int, int], CellFacts]) -> None:
    """A cell is a mountain by altitude, or by altitude and contrast with its neighbours:
    a flat high plateau is not one."""
    e = m.altitude
    pad = np.pad(e, 1, mode="edge")
    contrast = np.max([np.abs(pad[1 + j:1 + j + m.rows, 1 + i:1 + i + m.cols] - e)
                       for i in (-1, 0, 1) for j in (-1, 0, 1)], 0)
    high = ~m.water & ((e > 2400) | ((e > 1500) & (contrast > 500)))
    for r, q in zip(*(v.tolist() for v in np.nonzero(high))):
        t = land[q, r].temperature
        m.mountain[r, q] = rules.mountain_of(float(e[r, q]), t)
        m.ground[r, q] = rules.mountain_ground(t)
        m.plants[r, q], m.cover[r, q] = "", 0.0
