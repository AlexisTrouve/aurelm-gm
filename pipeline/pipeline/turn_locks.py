"""Writing a turn's columns without undoing the GM's corrections.

WHAT: `update_unlocked` writes turn columns, minus those the GM locked from the
app (`turn_turns.gm_fields`, a JSON list of column names).

WHY: preanalysis runs again over EVERY turn at each sync, so an unchecked column
silently loses the GM's text the next time new turns come in.
"""

from __future__ import annotations

import json
import sqlite3
from collections.abc import Mapping


def locked_fields(conn: sqlite3.Connection, turn_id: int) -> set[str]:
    """Column names the GM locked on this turn; empty when unset or unreadable."""
    row = conn.execute("SELECT gm_fields FROM turn_turns WHERE id = ?", (turn_id,)).fetchone()
    if not row or not row[0]:
        return set()
    try:
        return set(json.loads(row[0]))
    except (json.JSONDecodeError, TypeError):
        return set()


def update_unlocked(conn: sqlite3.Connection, turn_id: int, fields: Mapping[str, object]) -> None:
    """Write `fields` (column -> value) on the turn, except those the GM locked.

    Column names come from the pipeline's own code, never from data.
    """
    locked = locked_fields(conn, turn_id)
    kept = {col: value for col, value in fields.items() if col not in locked}
    if kept:
        conn.execute(
            f"UPDATE turn_turns SET {', '.join(f'{col} = ?' for col in kept)} WHERE id = ?",
            (*kept.values(), turn_id),
        )
