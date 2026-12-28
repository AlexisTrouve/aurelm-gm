"""Integration tests for the pipeline runner."""

import os
import sqlite3
import tempfile
from pathlib import Path

from pipeline.db import init_db, get_connection, register_civilization
from pipeline.loader import load_directory
from pipeline.runner import run_pipeline, _normalize_for_dedup


# Three invented turns: one GM file and one player file each.
SAMPLE_DIR = Path(__file__).resolve().parents[2] / "examples" / "sample-turns"


class TestNormalization:
    """Test programmatic normalization (case + plural dedup)."""

    def test_normalize_strips_plural_s(self):
        assert _normalize_for_dedup("Loups Guetteurs") == "loup guetteur"

    def test_normalize_singular_matches_plural(self):
        assert _normalize_for_dedup("Loup Guetteur") == _normalize_for_dedup("Loups Guetteurs")

    def test_normalize_case_insensitive(self):
        assert _normalize_for_dedup("loups guetteurs") == _normalize_for_dedup("Loups Guetteurs")

    def test_normalize_hyphenated(self):
        assert _normalize_for_dedup("Vals-clairs") == _normalize_for_dedup("Val-clair")

    def test_normalize_autel_pluriel(self):
        assert _normalize_for_dedup("Autels des Fondateurs") == _normalize_for_dedup("Autel des Fondateurs")


class TestDBInit:
    """Test database initialization."""

    def test_init_creates_tables(self):
        with tempfile.NamedTemporaryFile(suffix=".db", delete=False) as f:
            db_path = f.name
        try:
            init_db(db_path)
            conn = get_connection(db_path)
            tables = conn.execute(
                "SELECT name FROM sqlite_master WHERE type='table'"
            ).fetchall()
            table_names = {row[0] for row in tables}
            assert "civ_civilizations" in table_names
            assert "turn_raw_messages" in table_names
            assert "turn_turns" in table_names
            assert "entity_entities" in table_names
            conn.close()
        finally:
            os.unlink(db_path)

    def test_register_civilization_idempotent(self):
        with tempfile.NamedTemporaryFile(suffix=".db", delete=False) as f:
            db_path = f.name
        try:
            init_db(db_path)
            id1 = register_civilization(db_path, "Test Civ", player_name="Player1")
            id2 = register_civilization(db_path, "Test Civ", player_name="Player1")
            assert id1 == id2
        finally:
            os.unlink(db_path)


class TestLoaderIntegration:
    """Test loading a directory of turns."""

    def test_load_sample_files(self):
        with tempfile.NamedTemporaryFile(suffix=".db", delete=False) as f:
            db_path = f.name
        try:
            init_db(db_path)
            count = load_directory(str(SAMPLE_DIR), db_path)
            assert count == 6  # one message per file
        finally:
            os.unlink(db_path)


class TestFullPipeline:
    """Integration test: run the full pipeline on the sample turns."""

    def test_pipeline_end_to_end_no_llm(self):
        """Run full pipeline without LLM on the sample turns."""
        with tempfile.NamedTemporaryFile(suffix=".db", delete=False) as f:
            db_path = f.name
        try:
            stats = run_pipeline(
                data_dir=str(SAMPLE_DIR),
                db_path=db_path,
                civ_name="Civilisation de la Jonction",
                player_name="Tessel",
                use_llm=False,
                extraction_version="v1-baseline",
            )

            # Check stats
            assert stats["messages_loaded"] > 0
            assert stats["turns_created"] > 0
            assert stats["segments_created"] > 0

            # Check DB contents
            conn = get_connection(db_path)

            # Check turns exist
            turn_count = conn.execute("SELECT count(*) FROM turn_turns").fetchone()[0]
            assert turn_count == 3

            # Check segments exist
            seg_count = conn.execute("SELECT count(*) FROM turn_segments").fetchone()[0]
            assert seg_count > 0

            # Entity extraction requires LLM (--no-llm skips it)
            # Just check the table exists and query doesn't crash
            entity_count = conn.execute("SELECT count(*) FROM entity_entities").fetchone()[0]

            # Check pipeline run was recorded
            run = conn.execute(
                "SELECT status FROM pipeline_runs ORDER BY id DESC LIMIT 1"
            ).fetchone()
            assert run[0] == "completed"

            # Check civilization was registered
            civ = conn.execute(
                "SELECT name FROM civ_civilizations WHERE name = ?",
                ("Civilisation de la Jonction",),
            ).fetchone()
            assert civ is not None

            conn.close()
        finally:
            os.unlink(db_path)

    def test_pipeline_saves_pj_turn_stats(self):
        """Verify PJ extraction stats are persisted to pipeline_turn_stats even without LLM."""
        with tempfile.NamedTemporaryFile(suffix=".db", delete=False) as f:
            db_path = f.name
        try:
            run_pipeline(
                data_dir=str(SAMPLE_DIR),
                db_path=db_path,
                civ_name="Civilisation de la Jonction",
                use_llm=False,
                extraction_version="v1-baseline",
            )

            conn = get_connection(db_path)

            # pipeline_turn_stats table must exist (migration 008)
            table_exists = conn.execute(
                "SELECT name FROM sqlite_master WHERE type='table' AND name='pipeline_turn_stats'"
            ).fetchone()
            assert table_exists is not None

            # At least one PJ row should have been inserted (source='pj')
            pj_count = conn.execute(
                "SELECT COUNT(*) FROM pipeline_turn_stats WHERE source='pj'"
            ).fetchone()[0]
            assert pj_count > 0, "Expected PJ turn stats to be recorded"

            # PJ rows should have text_chars > 0 (player text was read)
            # and zero entity counts (no extraction on PJ text)
            row = conn.execute(
                "SELECT text_chars, raw_entities, final_entities FROM pipeline_turn_stats WHERE source='pj' LIMIT 1"
            ).fetchone()
            assert row["text_chars"] > 0
            assert row["raw_entities"] == 0
            assert row["final_entities"] == 0

            conn.close()
        finally:
            os.unlink(db_path)

    def test_pipeline_creates_summaries(self):
        """Check that extractive summaries are created for turns."""
        with tempfile.NamedTemporaryFile(suffix=".db", delete=False) as f:
            db_path = f.name
        try:
            run_pipeline(
                data_dir=str(SAMPLE_DIR),
                db_path=db_path,
                civ_name="Civilisation de la Jonction",
                use_llm=False,
                extraction_version="v1-baseline",
            )

            conn = get_connection(db_path)
            summaries = conn.execute(
                "SELECT summary FROM turn_turns WHERE summary IS NOT NULL"
            ).fetchall()
            assert len(summaries) > 0, "Should have at least one summary"
            # Check summaries are non-empty
            for row in summaries:
                assert row[0] and len(row[0]) > 0
            conn.close()
        finally:
            os.unlink(db_path)
