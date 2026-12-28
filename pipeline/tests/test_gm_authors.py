"""GM identity comes from configuration, not from code.

WHAT: covers runner._find_gm_author_id and the bot-mode guard of run_pipeline.
WHY: a name in the code would fit one game only; the GM is passed in
(--gm-authors / bot config). These tests pin the three documented behaviours:
match by name prefix or by author id, "configured but absent" -> no GM turn,
"nothing configured" -> first real author (file import only, refused in bot mode).
"""

import pytest

from pipeline.ingestion import RawMessage
from pipeline.runner import _find_gm_author_id, run_pipeline


def _msg(i: int, author_id: str, author_name: str) -> RawMessage:
    return RawMessage(
        id=i, discord_message_id=f"m{i}", channel_id="c", author_id=author_id,
        author_name=author_name, content=f"texte {i}", timestamp=f"2024-01-0{i}",
    )


PLAYER = _msg(1, "p1", "Joueuse Lise")
GM_DATED = _msg(2, "g1", "Maître Odran (05/02/2031)")


def test_name_prefix_match_is_case_insensitive():
    # A dated author line still matches the bare configured name.
    assert _find_gm_author_id([PLAYER, GM_DATED], ["maître odran"]) == "g1"


def test_author_id_match():
    # Discord user ids (gm_discord_ids) identify the GM even if the name changed.
    assert _find_gm_author_id([PLAYER, GM_DATED], ["g1"]) == "g1"


def test_configured_gm_absent_yields_no_gm(capsys):
    # A player-only batch must NOT promote the player to GM.
    assert _find_gm_author_id([PLAYER], ["Maître Odran"]) == ""
    assert "None of the configured GM authors" in capsys.readouterr().out


def test_no_config_falls_back_to_first_real_author(capsys):
    placeholder = _msg(3, "__synthetic_player__", "__player__")
    assert _find_gm_author_id([placeholder, GM_DATED, PLAYER], []) == "g1"
    assert "No GM authors configured" in capsys.readouterr().out


def test_bot_mode_requires_gm_authors(tmp_path):
    # Live Discord batches can start with a player: guessing there would
    # silently misclassify turns, so bot mode refuses an empty GM config.
    with pytest.raises(ValueError, match="Aucun MJ configuré"):
        run_pipeline(db_path=str(tmp_path / "x.db"), messages=[PLAYER], civ_id=1,
                     channel_id="c", use_llm=False, gm_authors=["  "])
