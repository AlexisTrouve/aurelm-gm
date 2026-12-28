"""A turn field the GM locked survives the preanalysis stage.

Runs on a DB built by the real migrations. Each test locks ONE field, so that a
lock protecting its neighbour by accident would show.
"""

import json

import pytest

from pipeline.db import get_connection, init_db, run_migrations
from pipeline.turn_preanalysis import analyze_novelty, analyze_player_strategy, run_preanalysis


class _FakeLLM:
    def generate(self, **_):
        return json.dumps({"strategy": "Texte du modèle", "tags": ["expansion"]})


@pytest.fixture()
def db_path(tmp_path):
    path = str(tmp_path / "locks.db")
    init_db(path)
    run_migrations(path)
    conn = get_connection(path)
    conn.execute("INSERT INTO civ_civilizations (id, name) VALUES (1, 'Val')")
    conn.commit()
    conn.close()
    return path


@pytest.fixture()
def conn(db_path):
    c = get_connection(db_path)
    c.execute("INSERT INTO turn_turns (id, civ_id, turn_number, raw_message_ids) VALUES (1,1,1,'[]')")
    c.execute("INSERT INTO turn_segments (turn_id, segment_order, segment_type, content, source) "
              "VALUES (1, 0, 'narrative', 'Nous partons au nord.', 'pj')")
    yield c
    c.close()


def _lock(conn, field, value):
    conn.execute(f"UPDATE turn_turns SET {field} = ?, gm_fields = ? WHERE id = 1",
                 (value, json.dumps([field])))


def _read(conn, field):
    return conn.execute(f"SELECT {field} FROM turn_turns WHERE id = 1").fetchone()[0]


def test_novelty_lock(conn):
    _lock(conn, "novelty_summary", "MJ")
    analyze_novelty(conn, 1, 1)
    assert _read(conn, "novelty_summary") == "MJ"


@pytest.mark.parametrize("locked,free", [("player_strategy", "strategy_tags"),
                                         ("strategy_tags", "player_strategy")])
def test_strategy_and_its_tags_lock_separately(conn, locked, free):
    _lock(conn, locked, "MJ")
    analyze_player_strategy(conn, 1, 1, _FakeLLM(), "fake")
    assert _read(conn, locked) == "MJ"
    assert _read(conn, free) is not None


def test_a_sync_keeps_the_locked_novelty_of_an_old_turn(conn, db_path):
    """Through the stage's entry point, which goes over all turns at each sync."""
    conn.execute("INSERT INTO turn_turns (id, civ_id, turn_number, raw_message_ids) VALUES (2,1,2,'[]')")
    _lock(conn, "novelty_summary", "MJ")
    conn.commit()
    run_preanalysis(db_path, "fake", None, civ_id=1, use_llm=False)
    values = [r[0] for r in conn.execute("SELECT novelty_summary FROM turn_turns ORDER BY id")]
    assert values == ["MJ", ""]
