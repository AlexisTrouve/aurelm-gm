"""Regression: fuzzy entity matching must handle CJK names (cross-language seed).

The fuzzy prefilter skipped names shorter than 4 chars as noise — a latin-oriented
floor that dropped ALL Chinese aliases (2-3 chars), so a seeded ZH name like
草屑 never resolved to its canonical FR entity. This locks the CJK-aware floor.
"""

from __future__ import annotations

from pipeline.fact_extractor import FactExtractor


def _fe() -> FactExtractor:
    # fuzzy_prefilter_entities doesn't touch the LLM, so skip __init__.
    return FactExtractor.__new__(FactExtractor)


def test_cjk_aliases_match_in_chinese_text():
    lookup = {
        "草屑": {"canonical_name": "Brin-de-Paille", "entity_type": "person"},
        "隐士人": {"canonical_name": "Ermite", "entity_type": "person"},
        "海风": {"canonical_name": "Brise-Marine", "entity_type": "person"},
    }
    text = "在河边，草屑看着隐士人，然后离开了。"   # has 草屑 + 隐士人, not 海风
    got = {m["canonical_name"] for m in _fe().fuzzy_prefilter_entities(text, lookup)}
    assert "Brin-de-Paille" in got     # 2-char CJK name resolved
    assert "Ermite" in got            # 3-char CJK name resolved
    assert "Brise-Marine" not in got   # its alias is absent from the text


def test_short_latin_names_still_skipped():
    # The latin floor (>=4) is preserved: a 2-char latin alias stays filtered.
    lookup = {"ab": {"canonical_name": "Ab", "entity_type": "person"}}
    got = {m["canonical_name"] for m in _fe().fuzzy_prefilter_entities("ab cd ab", lookup)}
    assert got == set()
