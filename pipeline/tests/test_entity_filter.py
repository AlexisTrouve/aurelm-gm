"""Tests for entity noise filtering (structural + semantic)."""

from pipeline.entity_filter import is_noise_entity, ExtractedEntity, VALID_ENTITY_TYPES


class TestIsNoiseEntity:
    """Test structural noise detection for entity names."""

    def test_rejects_urls(self):
        assert is_noise_entity("https://example.com")

    def test_rejects_short_strings(self):
        assert is_noise_entity("ab")
        assert is_noise_entity("x")

    def test_rejects_markdown_artifacts(self):
        assert is_noise_entity("**bold text**")
        assert is_noise_entity("__underlined__")

    def test_rejects_pure_numbers(self):
        assert is_noise_entity("42")
        assert is_noise_entity("1234")

    def test_rejects_article_only(self):
        assert is_noise_entity("Le")
        assert is_noise_entity("Les")
        assert is_noise_entity("Du")

    def test_rejects_trailing_preposition(self):
        assert is_noise_entity("Chef du")
        assert is_noise_entity("Gardiens de")

    def test_rejects_colon(self):
        assert is_noise_entity("Choix: libre")

    def test_rejects_long_strings(self):
        assert is_noise_entity("a" * 51)

    def test_rejects_sentence_fragments(self):
        assert is_noise_entity("Notre marche dura trois jours sans repos")
        assert is_noise_entity("Notre marche fut longue, puis rude.")
        assert is_noise_entity("Nous avons fait demi tour hier.")
        assert is_noise_entity("Que la porte reste ouverte ici.")

    def test_rejects_multiline(self):
        assert is_noise_entity("First\nSecond")

    def test_rejects_parenthesis_artifacts(self):
        assert is_noise_entity("(something")
        assert is_noise_entity("something)")

    def test_rejects_no_alpha(self):
        assert is_noise_entity("123!@#")

    def test_accepts_real_game_entities(self):
        assert not is_noise_entity("Loups Guetteurs")
        assert not is_noise_entity("Pierre Chantante")
        assert not is_noise_entity("Velkarites")
        assert not is_noise_entity("Ravin Salin")
        assert not is_noise_entity("Conclave des Arpenteurs")
        assert not is_noise_entity("Masques de Sel")

    def test_accepts_non_generic_single_words(self):
        # Non-generic single words pass through (could be game-specific)
        assert not is_noise_entity("farouche")
        assert not is_noise_entity("Sistres")
        assert not is_noise_entity("Jonction")
        assert not is_noise_entity("Grumelins")

    def test_rejects_generic_single_words(self):
        # Generic French nouns are noise when standing alone
        assert is_noise_entity("village")
        assert is_noise_entity("Montagne")
        assert is_noise_entity("Créature")
        assert is_noise_entity("Sculpteurs")

    def test_accepts_compound_names_with_generic_root(self):
        # Compound names built from generic roots are game-specific — keep them
        assert not is_noise_entity("Montagne-Blanche")    # hyphenated
        assert not is_noise_entity("Fendeurs d'ardoises")  # apostrophe
        assert not is_noise_entity("Conclave des Arpenteurs")
        assert not is_noise_entity("Vals-clairs")         # hyphenated


class TestExtractedEntity:
    """Test ExtractedEntity dataclass."""

    def test_creation(self):
        ent = ExtractedEntity(text="Velkarites", label="civilization", context="Les Velkarites arrivent")
        assert ent.text == "Velkarites"
        assert ent.label == "civilization"
        assert ent.context == "Les Velkarites arrivent"

    def test_certainty_default(self):
        """Certainty defaults to 0 (not set) for backward compatibility."""
        ent = ExtractedEntity(text="Test", label="place", context="")
        assert ent.certainty == 0

    def test_certainty_explicit(self):
        """Certainty can be set explicitly."""
        ent = ExtractedEntity(text="Test", label="place", context="", certainty=3)
        assert ent.certainty == 3


class TestValidEntityTypes:
    """Test valid entity type constants."""

    def test_all_types_present(self):
        expected = {"person", "place", "technology", "institution", "resource",
                    "creature", "event", "civilization", "caste", "belief"}
        assert VALID_ENTITY_TYPES == expected


class TestPersonGenericNouns:
    """Generic person common-nouns (narrative corpora) are filtered as noise,
    but compound / proper character names are kept."""

    def test_generic_person_nouns_are_noise(self):
        for name in ["Fille", "Vieux", "Femme", "Homme", "Jeune homme",
                     "Garçon", "Enfant", "Étranger", "Gens"]:
            assert is_noise_entity(name), f"{name!r} should be noise"

    def test_compound_character_names_kept(self):
        for name in ["Fille des Moulins", "Vieux-Chêne", "Brise-Marine",
                     "Brin-de-Paille", "Mère-des-Lampes"]:
            assert not is_noise_entity(name), f"{name!r} should be kept"
