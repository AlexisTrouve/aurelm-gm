"""Every map event carries the turn it happens in (map_cell_events.turn_id).

Rule under test, for the six tools that log events: an explicit turnNumber wins and must
exist; otherwise the acting civ's latest turn; otherwise the latest turn of the database;
otherwise NULL. A refused turn writes NOTHING. Via the real dispatch path.
"""
from __future__ import annotations

import sqlite3

import pytest

from bot.tests.conftest import SEED_SCHEMA
from bot.tool_definitions import TOOL_DEFINITIONS
from bot.tools import dispatch_tool, record_event

# Turn ids are deliberately out of step with turn numbers, and both civs own a T3, so
# that picking "the highest id" or "any T3" gives a wrong answer.
VALLONS_T1, MAREES_T3, VALLONS_T3, VALLONS_T4, MAREES_T6, VALLONS_T2 = 1, 2, 3, 4, 5, 6
TURNS = [
    (VALLONS_T1, 1, 1), (MAREES_T3, 2, 3), (VALLONS_T3, 1, 3),
    (VALLONS_T4, 1, 4), (MAREES_T6, 2, 6), (VALLONS_T2, 1, 2),
]

# One valid call per event-writing tool; all of them act for civ 1 (Vallons).
CALLS = {
    "foundSettlement": {"civName": "Vallons", "at": "Vieux Phare", "name": "Phare-Neuf"},
    "expandTerritory": {"civName": "Vallons", "toward": "E"},
    "cedeTerritory": {"fromCiv": "Vallons", "toCiv": "Marées", "at": "Gué Clair", "amount": 2},
    "moveEntity": {"entityName": "Oriane", "to": "Gué Clair"},
    "recordEvent": {"kind": "battle", "at": "Gué Clair", "description": "raid",
                    "civName": "Vallons"},
    "annotate": {"at": "Gué Clair", "label": "Gué Sombre", "note": "à revoir",
                 "civName": "Vallons"},
}


@pytest.fixture
def world():
    """A 5x1 strip: Vallons, Vallons, free, Marées, free — no turn yet."""
    conn = sqlite3.connect(":memory:")
    conn.executescript(SEED_SCHEMA)
    conn.executescript("""
        INSERT INTO civ_civilizations (id, name, player_name)
            VALUES (1, 'Vallons', 'A'), (2, 'Marées', 'B');
        INSERT INTO entity_entities (id, canonical_name, entity_type, civ_id)
            VALUES (1, 'Oriane', 'person', 1), (2, 'Le Colporteur', 'person', NULL);
        INSERT INTO map_maps (id, name) VALUES (1, 'Terre');
        INSERT INTO map_cells (map_id, q, r, terrain_type, controlling_civ_id, label) VALUES
            (1, 0, 0, 'plain', 1, 'Hautval'), (1, 1, 0, 'plain', 1, 'Gué Clair'),
            (1, 2, 0, 'forest', NULL, NULL), (1, 3, 0, 'coast', 2, 'Port Brume'),
            (1, 4, 0, 'coast', NULL, 'Vieux Phare');
    """)
    yield conn
    conn.close()


@pytest.fixture
def played(world):
    """The same world with turns for both civs."""
    world.executemany(
        "INSERT INTO turn_turns (id, civ_id, turn_number, raw_message_ids) "
        "VALUES (?, ?, ?, '[]')", TURNS)
    world.commit()
    return world


def _event_turns(conn) -> list:
    return [t for (t,) in conn.execute("SELECT turn_id FROM map_cell_events ORDER BY id")]


def _snapshot(conn) -> dict:
    """Everything a map write can touch, to prove that nothing was written."""
    return {t: conn.execute(f"SELECT * FROM {t} ORDER BY 1, 2, 3").fetchall()
            for t in ("map_cells", "map_cell_events", "map_entity_pawns", "map_cell_discovery")}


@pytest.mark.parametrize("tool", CALLS)
def test_default_is_the_latest_turn_of_the_acting_civ(played, tool):
    dispatch_tool(played, tool, CALLS[tool])
    turns = _event_turns(played)
    assert turns and set(turns) == {VALLONS_T4}   # not T6 (other civ), not the last id


@pytest.mark.parametrize("tool", CALLS)
def test_explicit_turn_is_the_acting_civs_own(played, tool):
    dispatch_tool(played, tool, {**CALLS[tool], "turnNumber": 3})
    turns = _event_turns(played)
    assert turns and set(turns) == {VALLONS_T3}   # both civs own a T3


def test_the_other_civ_gets_its_own_t3(played):
    dispatch_tool(played, "recordEvent",
                  {**CALLS["recordEvent"], "civName": "Marées", "turnNumber": 3})
    assert _event_turns(played) == [MAREES_T3]


@pytest.mark.parametrize("tool", CALLS)
def test_unknown_turn_is_refused_and_writes_nothing(played, tool):
    before = _snapshot(played)
    # T6 exists, but only for the other civ: it must not be borrowed.
    out = dispatch_tool(played, tool, {**CALLS[tool], "turnNumber": 6})
    assert "tour 6" in out and "Vallons" in out and "✓" not in out
    assert _snapshot(played) == before
    assert not played.in_transaction              # nothing pending for a later commit


@pytest.mark.parametrize("tool", CALLS)
def test_without_any_turn_the_event_is_logged_undated(world, tool):
    out = dispatch_tool(world, tool, CALLS[tool])
    turns = _event_turns(world)
    assert "✓" in out and turns and set(turns) == {None}


def test_explicit_turn_is_refused_when_no_turn_exists(world):
    out = dispatch_tool(world, "recordEvent", {**CALLS["recordEvent"], "turnNumber": 1})
    assert "tour 1" in out and _event_turns(world) == []


def test_a_civ_without_turns_falls_back_to_the_latest_of_the_database(played):
    played.execute("INSERT INTO civ_civilizations (id, name) VALUES (3, 'Dunes')")
    dispatch_tool(played, "recordEvent", {**CALLS["recordEvent"], "civName": "Dunes"})
    assert _event_turns(played) == [MAREES_T6]


@pytest.mark.parametrize("tool, call", [
    ("annotate", {"at": "Gué Clair", "note": "à revoir"}),
    ("recordEvent", {"kind": "disaster", "at": "Gué Clair", "description": "crue"}),
    # A people the base does not know is legal in recordEvent: it is only a label.
    ("recordEvent", {"kind": "battle", "at": "Gué Clair", "description": "raid",
                     "civName": "Nomades"}),
    ("moveEntity", {"entityName": "Colporteur", "to": "Gué Clair"}),
])
def test_no_civ_defaults_to_the_latest_turn_of_the_database(played, tool, call):
    dispatch_tool(played, tool, call)
    assert _event_turns(played) == [MAREES_T6]


def test_explicit_turn_without_civ_must_be_unambiguous(played):
    call = {"at": "Gué Clair", "note": "à revoir"}
    before = _snapshot(played)
    out = dispatch_tool(played, "annotate", {**call, "turnNumber": 3})
    assert "civName" in out and "Vallons" in out and "Marées" in out
    assert _snapshot(played) == before            # two T3: guessing would misdate it

    dispatch_tool(played, "annotate", {**call, "turnNumber": 4})   # only one T4
    dispatch_tool(played, "annotate", {**call, "turnNumber": 3, "civName": "Marées"})
    assert _event_turns(played) == [VALLONS_T4, MAREES_T3]


def test_move_entity_civ_name_overrides_the_entitys_civ(played):
    dispatch_tool(played, "moveEntity",
                  {"entityName": "Colporteur", "to": "Gué Clair", "civName": "Marées",
                   "turnNumber": 3})
    assert _event_turns(played) == [MAREES_T3]


@pytest.mark.parametrize("tool", ["annotate", "moveEntity"])
def test_unknown_civ_name_is_refused(played, tool):
    before = _snapshot(played)
    out = dispatch_tool(played, tool, {**CALLS[tool], "civName": "Inconnus"})
    assert "Inconnus" in out and _snapshot(played) == before


def test_abort_turn_discards_every_dated_write(played):
    before = _snapshot(played)
    dispatch_tool(played, "beginTurn", {})
    for tool, call in CALLS.items():
        # The cession runs last: the others need Vallons to still own its provinces.
        if tool != "cedeTerritory":
            assert "✓" in dispatch_tool(played, tool, {**call, "turnNumber": 3})
    cede = {**CALLS["cedeTerritory"], "at": "Hautval", "turnNumber": 3}
    assert "✓" in dispatch_tool(played, "cedeTerritory", cede)
    # A refusal mid-turn must neither commit nor drop the pending writes.
    pending = _event_turns(played)
    dispatch_tool(played, "recordEvent", {**CALLS["recordEvent"], "at": "Hautval",
                                          "turnNumber": 99})
    assert _event_turns(played) == pending and set(pending) == {VALLONS_T3}
    dispatch_tool(played, "abortTurn", {})
    assert _snapshot(played) == before


def test_game_time_is_independent_and_old_calls_still_work(played):
    """The external consumer calls without turnNumber: its stamp is stored verbatim."""
    record_event(played, "Terre", "battle", "Gué Clair", "raid", "Vallons", 120)
    assert played.execute("SELECT turn_id, game_time FROM map_cell_events").fetchall() == [
        (VALLONS_T4, 120)]


def test_read_back_shows_the_turn_when_there_is_one(played):
    dispatch_tool(played, "recordEvent", {**CALLS["recordEvent"], "turnNumber": 3})
    # T0 is a real turn number, and an event from before this feature has no turn.
    played.execute("INSERT INTO turn_turns (id, civ_id, turn_number, raw_message_ids) "
                   "VALUES (7, 1, 0, '[]')")
    dispatch_tool(played, "recordEvent",
                  {**CALLS["recordEvent"], "description": "origine", "turnNumber": 0})
    played.execute("INSERT INTO map_cell_events (map_id, q, r, description, event_type) "
                   "VALUES (1, 1, 0, 'ancien', 'note')")
    history = dispatch_tool(played, "getCellHistory", {"mapName": "Terre", "q": 1, "r": 0})
    ground = dispatch_tool(played, "groundCivTerrain",
                           {"civName": "Vallons", "fog": False, "eventsPerCell": 5})
    for out in (history, ground):
        assert "[battle] (tour 3) raid" in out
        assert "[battle] (tour 0) origine" in out
        assert "[note] ancien" in out


def test_schemas_expose_an_optional_turn_number():
    schemas = {t["name"]: t["input_schema"] for t in TOOL_DEFINITIONS}
    for tool in CALLS:
        assert schemas[tool]["properties"]["turnNumber"]["type"] == "integer"
        assert "turnNumber" not in schemas[tool]["required"]
    for tool in ("annotate", "moveEntity"):
        assert "civName" in schemas[tool]["properties"]
        assert "civName" not in schemas[tool]["required"]
