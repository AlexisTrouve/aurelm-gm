"""A sync pays the strategy analysis once per turn, not once per past turn."""

import json

import pytest

from pipeline.db import get_connection, init_db, run_migrations
from pipeline.turn_preanalysis import run_preanalysis


class _CountingLLM:
    """Records the prompts it is asked; answers `reply`."""

    def __init__(self, reply="Partir au nord"):
        self.reply = reply
        self.prompts = []

    def generate(self, *, prompt, **_):
        self.prompts.append(prompt)
        return json.dumps({"strategy": self.reply, "tags": ["exploration"]})


@pytest.fixture()
def db(tmp_path):
    path = str(tmp_path / "cost.db")
    init_db(path)
    run_migrations(path)
    conn = get_connection(path)
    conn.execute("INSERT INTO civ_civilizations (id, name) VALUES (1, 'Val')")
    conn.commit()
    yield path, conn
    conn.close()


def _add_turn(conn, n, answer=True):
    conn.execute("INSERT INTO turn_turns (id, civ_id, turn_number, raw_message_ids) "
                 "VALUES (?, 1, ?, '[]')", (n, n))
    if answer:
        _add_answer(conn, n)
    conn.commit()


def _add_answer(conn, n):
    conn.execute("INSERT INTO turn_segments (turn_id, segment_order, segment_type, content, source) "
                 "VALUES (?, 0, 'narrative', ?, 'pj')", (n, f"réponse du tour {n}"))
    conn.commit()


def _sync(path, llm):
    return run_preanalysis(path, "fake", llm, civ_id=1)


def test_only_the_new_turn_is_analyzed_at_the_next_sync(db):
    path, conn = db
    _add_turn(conn, 1)
    _add_turn(conn, 2)
    llm = _CountingLLM()
    _sync(path, llm)
    assert len(llm.prompts) == 2

    _add_turn(conn, 3)
    later = _CountingLLM("Autre idée")
    _sync(path, later)
    assert len(later.prompts) == 1 and "réponse du tour 3" in later.prompts[0]
    assert [r[0] for r in conn.execute("SELECT player_strategy FROM turn_turns ORDER BY id")] == [
        "Partir au nord", "Partir au nord", "Autre idée"]


def test_a_late_answer_is_analyzed(db):
    path, conn = db
    _add_turn(conn, 1, answer=False)
    llm = _CountingLLM()
    _sync(path, llm)
    assert llm.prompts == []
    _add_answer(conn, 1)
    _sync(path, llm)
    assert len(llm.prompts) == 1


def test_an_empty_analysis_is_tried_again(db):
    path, conn = db
    _add_turn(conn, 1)
    _sync(path, _CountingLLM(""))
    again = _CountingLLM()
    _sync(path, again)
    assert len(again.prompts) == 1


def test_no_call_when_the_gm_locked_both_fields_empty(db):
    path, conn = db
    _add_turn(conn, 1)
    conn.execute("UPDATE turn_turns SET gm_fields = '[\"player_strategy\", \"strategy_tags\"]'")
    conn.commit()
    llm = _CountingLLM()
    _sync(path, llm)
    assert llm.prompts == []
