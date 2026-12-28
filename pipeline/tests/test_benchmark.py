"""Tests for benchmark scoring logic."""

import pytest
from dataclasses import dataclass

from benchmark import normalize, filter_reference_by_text, score_extraction, parse_turn_arg


# --- normalize ---

class TestNormalize:
    def test_lowercase(self):
        assert normalize("Conclave des Arpenteurs") == "conclave des arpenteurs"

    def test_strip_accents(self):
        assert normalize("Épreuve du Col") == "epreuve du col"
        assert normalize("Caste de l'Ombre") == "caste de l'ombre"

    def test_strip_article_le(self):
        assert normalize("Le Ravin") == "ravin"

    def test_strip_article_la(self):
        assert normalize("La Jonction") == "jonction"

    def test_strip_article_les(self):
        assert normalize("Les Anciens") == "anciens"

    def test_strip_article_l_apostrophe(self):
        assert normalize("L'Ermite") == "ermite"
        # curly apostrophe
        assert normalize("L’Ermite") == "ermite"

    def test_no_article(self):
        assert normalize("Ravin Salin") == "ravin salin"

    def test_empty(self):
        assert normalize("") == ""

    def test_whitespace(self):
        assert normalize("  Foo  ") == "foo"


# --- filter_reference_by_text ---

SAMPLE_REFERENCE = [
    {"name": "Conclave des Arpenteurs", "type": "institution", "aliases": ["Conseil des Arpenteurs"]},
    {"name": "Ravin Salin", "type": "place", "aliases": []},
    {"name": "Sistres", "type": "technology", "aliases": ["sistre"]},
]


class TestFilterReference:
    def test_name_match(self):
        text = "Le Conclave des Arpenteurs se reunit."
        result = filter_reference_by_text(SAMPLE_REFERENCE, text)
        assert len(result) == 1
        assert result[0]["name"] == "Conclave des Arpenteurs"

    def test_alias_match(self):
        text = "Le Conseil des Arpenteurs decide."
        result = filter_reference_by_text(SAMPLE_REFERENCE, text)
        assert len(result) == 1
        assert result[0]["name"] == "Conclave des Arpenteurs"

    def test_case_insensitive(self):
        text = "les sistres resonnent"
        result = filter_reference_by_text(SAMPLE_REFERENCE, text)
        assert len(result) == 1
        assert result[0]["name"] == "Sistres"

    def test_no_match(self):
        text = "Rien de special."
        result = filter_reference_by_text(SAMPLE_REFERENCE, text)
        assert len(result) == 0

    def test_multiple_matches(self):
        text = "Le Conclave des Arpenteurs visite le Ravin Salin."
        result = filter_reference_by_text(SAMPLE_REFERENCE, text)
        assert len(result) == 2


# --- score_extraction ---

@dataclass
class FakeEntity:
    text: str
    label: str


class TestScoreExtraction:
    def test_perfect_match(self):
        extracted = [FakeEntity("Conclave des Arpenteurs", "institution")]
        reference = [{"name": "Conclave des Arpenteurs", "type": "institution", "aliases": []}]
        scores = score_extraction(extracted, reference)
        assert scores["precision"] == 1.0
        assert scores["recall"] == 1.0
        assert scores["f1"] == 1.0
        assert scores["n_tp"] == 1
        assert scores["n_fp"] == 0
        assert scores["n_fn"] == 0

    def test_false_positive(self):
        extracted = [
            FakeEntity("Conclave des Arpenteurs", "institution"),
            FakeEntity("chasseurs", "person"),
        ]
        reference = [{"name": "Conclave des Arpenteurs", "type": "institution", "aliases": []}]
        scores = score_extraction(extracted, reference)
        assert scores["n_tp"] == 1
        assert scores["n_fp"] == 1
        assert scores["n_fn"] == 0
        assert scores["precision"] == pytest.approx(0.5)
        assert scores["recall"] == 1.0

    def test_false_negative(self):
        extracted = []
        reference = [{"name": "Conclave des Arpenteurs", "type": "institution", "aliases": []}]
        scores = score_extraction(extracted, reference)
        assert scores["n_tp"] == 0
        assert scores["n_fp"] == 0
        assert scores["n_fn"] == 1
        assert scores["precision"] == 0.0
        assert scores["recall"] == 0.0
        assert scores["f1"] == 0.0

    def test_alias_matching(self):
        extracted = [FakeEntity("Conseil des Arpenteurs", "institution")]
        reference = [
            {"name": "Conclave des Arpenteurs", "type": "institution", "aliases": ["Conseil des Arpenteurs"]}
        ]
        scores = score_extraction(extracted, reference)
        assert scores["n_tp"] == 1
        assert scores["n_fn"] == 0

    def test_accent_normalization(self):
        extracted = [FakeEntity("Epreuve du Feu", "event")]
        reference = [{"name": "Epreuve du Feu", "type": "event", "aliases": []}]
        scores = score_extraction(extracted, reference)
        assert scores["n_tp"] == 1

    def test_article_normalization(self):
        extracted = [FakeEntity("Le Ravin", "place")]
        reference = [{"name": "Ravin", "type": "place", "aliases": ["Le Ravin"]}]
        scores = score_extraction(extracted, reference)
        assert scores["n_tp"] == 1

    def test_no_double_count(self):
        """Same reference entity matched by two extracted entities -> only 1 TP."""
        extracted = [
            FakeEntity("Conclave des Arpenteurs", "institution"),
            FakeEntity("Conseil des Arpenteurs", "institution"),
        ]
        reference = [
            {"name": "Conclave des Arpenteurs", "type": "institution", "aliases": ["Conseil des Arpenteurs"]}
        ]
        scores = score_extraction(extracted, reference)
        assert scores["n_tp"] == 1
        assert scores["n_fp"] == 1  # second match becomes FP since ref already matched

    def test_empty_both(self):
        scores = score_extraction([], [])
        assert scores["precision"] == 0.0
        assert scores["recall"] == 0.0
        assert scores["f1"] == 0.0


# --- parse_turn_arg ---

class TestParseTurnArg:
    def test_last(self):
        assert parse_turn_arg("last", 14) == [13]

    def test_single(self):
        assert parse_turn_arg("5", 14) == [4]

    def test_multiple(self):
        assert parse_turn_arg("1,5,14", 14) == [0, 4, 13]

    def test_out_of_range(self):
        with pytest.raises(ValueError, match="out of range"):
            parse_turn_arg("15", 14)

    def test_zero(self):
        with pytest.raises(ValueError, match="out of range"):
            parse_turn_arg("0", 14)
