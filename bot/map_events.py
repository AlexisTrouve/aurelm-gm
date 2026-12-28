"""The map chronicle: the one place that writes and reads back map_cell_events.

WHY a module of its own: every map write tool (foundSettlement, expandTerritory,
cedeTerritory, moveEntity, recordEvent, annotate) logs an event. With one INSERT per
tool, any rule about events had to be repeated six times, and was forgotten.

Nothing here commits: the calling tool owns the transaction, so an event always lives
or dies with the state change it describes (see begin_turn/abort_turn in tools.py).
"""

from __future__ import annotations

import sqlite3


def resolve_event_turn(conn: sqlite3.Connection, civ_id: int | None,
                       turn_number: int | None) -> int | None:
    """Which turn (turn_turns.id) does an event belong to?

    Default: the civ's latest turn, else the latest of the database, else None (an
    event may predate every turn). "Latest" is by turn NUMBER, not by id: turns can be
    ingested out of order.

    An explicit turn_number must exist: a typo silently stored as another turn would
    misplace the event on the map's timeline. Numbers are per civ, so without a civ it
    must also designate a single turn. Raises ValueError (French, GM-facing) otherwise.
    Call it BEFORE the first write of a tool, so that a refusal leaves nothing behind.
    """
    if turn_number is None:
        row = None
        if civ_id is not None:
            row = conn.execute(
                "SELECT id FROM turn_turns WHERE civ_id = ? "
                "ORDER BY turn_number DESC LIMIT 1", (civ_id,)).fetchone()
        if row is None:
            row = conn.execute(
                "SELECT id FROM turn_turns ORDER BY turn_number DESC, id DESC LIMIT 1"
            ).fetchone()
        return row[0] if row else None

    if civ_id is not None:
        row = conn.execute(
            "SELECT id FROM turn_turns WHERE civ_id = ? AND turn_number = ?",
            (civ_id, turn_number)).fetchone()
        if row is None:
            name = conn.execute(
                "SELECT name FROM civ_civilizations WHERE id = ?", (civ_id,)).fetchone()[0]
            raise ValueError(f"le tour {turn_number} n'existe pas pour {name}")
        return row[0]

    rows = conn.execute(
        "SELECT t.id, c.name FROM turn_turns t JOIN civ_civilizations c ON c.id = t.civ_id "
        "WHERE t.turn_number = ? ORDER BY c.name", (turn_number,)).fetchall()
    if not rows:
        raise ValueError(f"le tour {turn_number} n'existe pas")
    if len(rows) > 1:
        raise ValueError(f"plusieurs civilisations ont un tour {turn_number} "
                         f"({', '.join(name for _, name in rows)}) — précise civName")
    return rows[0][0]


def log_map_event(conn: sqlite3.Connection, map_id: int, q: int, r: int,
                  description: str, event_type: str, *,
                  turn_id: int | None, game_time: int | None = None) -> None:
    """Append one event to a province's chronicle (no commit).

    turn_id (from resolve_event_turn) has no default on purpose: a tool that forgets
    to date its events must fail loudly rather than write undated ones.
    game_time is unrelated to it: the external consumer's in-game year, stored
    verbatim, NULL when unstamped, never invented here.
    """
    conn.execute(
        "INSERT INTO map_cell_events "
        "(map_id, q, r, turn_id, description, event_type, game_time) "
        "VALUES (?, ?, ?, ?, ?, ?, ?)",
        (map_id, q, r, turn_id, description, event_type, game_time))


def turn_suffix(turn_number: int | None) -> str:
    """« (tour N) » after an event's kind; empty when undated. Turn 0 is a real turn."""
    return "" if turn_number is None else f" (tour {turn_number})"


def recent_events(conn: sqlite3.Connection, map_id: int, q: int, r: int, limit: int,
                  since_game_time: int | None = None) -> list[tuple[str, str, int | None]]:
    """The last `limit` chronicle events on a province, oldest-of-the-recent first.

    WHY: writes (foundSettlement/recordEvent/annotate) log to map_cell_events; without
    reading them back into the grounding, what the GM wrote never resurfaces in its own
    prompt — the write→read loop stays open. Returns
    [(event_type, description, turn_number or None), …].

    since_game_time (aging cutoff, computed by the game engine from its clock — Aurelm holds NO
    aging policy): when given, drop events older than the cutoff (`game_time < cutoff`).
    Unstamped events (game_time IS NULL) are NOT time-filtered — you can't compare NULL to
    a cutoff, and the game engine owns unknown-time handling. The LIMIT applies AFTER the cutoff,
    so it composes with eventsPerCell (the N most-recent events that survive the cutoff).
    """
    if limit <= 0:
        return []
    if since_game_time is None:
        rows = conn.execute(
            "SELECT e.event_type, e.description, t.turn_number FROM map_cell_events e "
            "LEFT JOIN turn_turns t ON t.id = e.turn_id "
            "WHERE e.map_id = ? AND e.q = ? AND e.r = ? ORDER BY e.id DESC LIMIT ?",
            (map_id, q, r, limit)).fetchall()
    else:
        rows = conn.execute(
            "SELECT e.event_type, e.description, t.turn_number FROM map_cell_events e "
            "LEFT JOIN turn_turns t ON t.id = e.turn_id "
            "WHERE e.map_id = ? AND e.q = ? AND e.r = ? "
            "AND (e.game_time IS NULL OR e.game_time >= ?) ORDER BY e.id DESC LIMIT ?",
            (map_id, q, r, since_game_time, limit)).fetchall()
    return list(reversed(rows))  # chronological within the recent window
