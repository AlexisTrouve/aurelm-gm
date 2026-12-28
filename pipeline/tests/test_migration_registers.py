"""The bot and the pipeline each record migrations in their own table.

A database created by one must open in the other, rows untouched: replaying
everything dies on migration 038 and leaves the app without its agent.
"""
import sqlite3
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO))

from bot.migrations import apply_migrations  # noqa: E402
from pipeline.db import init_db, register_civilization, run_migrations  # noqa: E402


def by_pipeline(db: str) -> None:
    init_db(db)
    run_migrations(db)


def add_relation(db: str) -> None:
    civ = register_civilization(db, "Civ")
    conn = sqlite3.connect(db)
    for i in (1, 2):
        conn.execute(
            "INSERT INTO entity_entities (id, canonical_name, entity_type, civ_id) VALUES (?, ?, 'place', ?)",
            (i, f"E{i}", civ),
        )
    conn.execute(
        "INSERT INTO entity_relations (source_entity_id, target_entity_id, relation_type, gm_lock) "
        "VALUES (1, 2, 'located_in', 1)"
    )
    conn.commit()
    conn.close()


def relations(db: str) -> list[tuple]:
    conn = sqlite3.connect(db)
    try:
        return conn.execute("SELECT * FROM entity_relations").fetchall()
    finally:
        conn.close()


@pytest.mark.parametrize(
    "order",
    [(by_pipeline, apply_migrations), (apply_migrations, by_pipeline)],
    ids=["pipeline then bot", "bot then pipeline"],
)
def test_a_database_crosses_from_one_runner_to_the_other(tmp_path, order):
    db = str(tmp_path / "a.db")
    first, second = order
    first(db)
    add_relation(db)
    before = relations(db)

    second(db)
    first(db)

    assert relations(db) == before and before
