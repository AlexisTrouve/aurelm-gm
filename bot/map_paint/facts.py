"""What a painting depends on, and its fingerprint.

Standard library only: the bot reads this every few seconds to know whether a map
changed, and must not carry numpy for it.
"""
from __future__ import annotations

import hashlib
import json
import sqlite3
from dataclasses import dataclass
from pathlib import Path
from typing import NamedTuple

# Raise it when the painter draws the same cells differently: every painted background
# is then painted again.
PAINTER_VERSION = 1

PACKS = Path(__file__).parent / "packs"


class CellFacts(NamedTuple):
    """The facts of a cell that show on the map. Its label or owner are not among them:
    they must not repaint it."""

    q: int
    r: int
    terrain: str
    biome: str
    elevation: float | None     # m, sea level = 0
    temperature: float | None   # yearly mean, °C
    sea: bool
    lake: bool
    lake_depth: float
    catchment: float            # km² drained by the river of the cell, 0 = no river


@dataclass(frozen=True)
class MapFacts:
    grid_type: str  # 'hex' or 'square'
    cols: int
    rows: int
    seed: int
    cells: list[CellFacts]

    def fingerprint(self, pack: str) -> str:
        """Same fingerprint = same image. `pack` is the digest of the asset pack."""
        return hashlib.sha256(repr((PAINTER_VERSION, pack, self)).encode()).hexdigest()


def read_facts(conn: sqlite3.Connection, map_id: int) -> MapFacts:
    row = conn.execute("SELECT grid_type, grid_cols, grid_rows, metadata FROM map_maps "
                       "WHERE id = ?", (map_id,)).fetchone()
    if row is None:
        raise LookupError(f"no map {map_id}")
    grid_type, cols, rows, meta = row
    cells = [_cell(q, r, terrain or "", json.loads(raw) if raw else {})
             for q, r, terrain, raw in conn.execute(
                 "SELECT q, r, terrain_type, metadata FROM map_cells WHERE map_id = ? "
                 # Outside the grid: the app does not draw it either.
                 "AND q BETWEEN 0 AND ? AND r BETWEEN 0 AND ? ORDER BY r, q",
                 (map_id, cols - 1, rows - 1))]
    # The app draws squares for anything that is not 'hex'.
    return MapFacts("hex" if grid_type == "hex" else "square", cols, rows,
                    abs(int(json.loads(meta or "{}").get("seed") or 0)), cells)


def _cell(q: int, r: int, terrain: str, facts: dict) -> CellFacts:
    water = facts.get("water") or {}
    terrain = terrain.lower()
    river = water.get("is_river")
    catchment = max(1.0, water.get("river_catchment_km2", 1.0)) if river else 0.0
    if facts.get("terrain_source") == "gm":
        # The GM picked this terrain in the app: the biome, altitude and climate that the
        # imported world gave the cell no longer describe it.
        facts, water = {}, {}
    return CellFacts(
        q, r, terrain, (facts.get("biome") or "").lower(),
        facts.get("elevation_m"), facts.get("temperature_c"),
        sea=bool(water.get("is_ocean")) or terrain in ("ocean", "sea"),
        lake=bool(water.get("is_lake")) or terrain == "lake",
        lake_depth=water.get("lake_depth_m", 30.0), catchment=catchment)


def active_pack() -> Path:
    """The pack folder in use, named by `packs/ACTIVE`."""
    return PACKS / (PACKS / "ACTIVE").read_text("utf-8").strip()


def pack_digest(folder: Path) -> str:
    """Identity of a pack's content: a painting made with another one is out of date."""
    manifest = (folder / "manifest.json").read_bytes()
    h = hashlib.sha256(manifest)
    for sheet in json.loads(manifest)["sheets"]:
        h.update((folder / sheet["file"]).read_bytes())
    return h.hexdigest()
