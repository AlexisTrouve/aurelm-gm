"""Kind of a named place: which icon the app's map shows for it.

Stored in `map_cells.metadata` under `place_kind` rather than in a column: the blob is
already there on every base, so nothing to migrate. Without a stored kind the app reads
it from the name ("Port ..." is a port). The app holds the same list in
gui/lib/models/place_kind.dart (one of its tests compares the two).
"""
from __future__ import annotations

import sqlite3

PLACE_KINDS = ("city", "village", "fort", "port", "ruins", "temple", "mine",
               "mountain", "forest", "river", "landmark")


def check_place_kind(kind: str | None) -> str | None:
    """Normalise a kind given by the agent. Raises ValueError when it is unknown."""
    k = (kind or "").strip().lower()
    if not k:
        return None
    if k not in PLACE_KINDS:
        raise ValueError(f"type de lieu inconnu « {kind} ». Valides : {', '.join(PLACE_KINDS)}")
    return k


def set_place_kind(conn: sqlite3.Connection, map_id: int, q: int, r: int, kind: str) -> None:
    """Store the kind, leaving the rest of the cell's metadata untouched."""
    conn.execute(
        "UPDATE map_cells SET metadata = json_set(COALESCE(metadata, '{}'), '$.place_kind', ?) "
        "WHERE map_id = ? AND q = ? AND r = ?", (kind, map_id, q, r))
