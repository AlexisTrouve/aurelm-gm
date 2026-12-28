"""A small world for the painter's tests: sea, a river, mountains, a forest."""
from __future__ import annotations

import json
import sqlite3
from pathlib import Path

from bot.migrations import apply_migrations

COLS, ROWS = 16, 12


def cell(q: int, r: int) -> tuple[str, dict]:
    if q <= 3:
        return "ocean", {"elevation_m": -900.0, "water": {"is_ocean": True}}
    facts = {"elevation_m": 3200.0 if q >= 13 else 200.0,
             "biome": "temperate_forest" if r < 5 else "grassland", "water": {}}
    if r == 7 and q <= 9:
        facts["water"] = {"is_river": True, "river_catchment_km2": 900_000 - q * 50_000}
    return "plain", facts


def make_world(path: Path, grid: str = "square") -> str:
    apply_migrations(str(path))
    conn = sqlite3.connect(path)
    conn.execute("INSERT INTO map_maps (id, name, grid_type, grid_cols, grid_rows, metadata) "
                 "VALUES (1, 'essai', ?, ?, ?, ?)", (grid, COLS, ROWS, json.dumps({"seed": 7})))
    conn.executemany(
        "INSERT INTO map_cells (map_id, q, r, terrain_type, metadata) VALUES (1, ?, ?, ?, ?)",
        [(q, r, t, json.dumps(f)) for r in range(ROWS) for q in range(COLS)
         for t, f in [cell(q, r)]])
    conn.commit()
    conn.close()
    return str(path)


def change_cell(db: str, q: int, r: int, terrain: str, **facts) -> None:
    conn = sqlite3.connect(db)
    conn.execute("UPDATE map_cells SET terrain_type = ?, metadata = ? "
                 "WHERE map_id = 1 AND q = ? AND r = ?", (terrain, json.dumps(facts), q, r))
    conn.commit()
    conn.close()
