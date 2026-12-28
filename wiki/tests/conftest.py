"""Shared fixtures for wiki generator tests -- in-memory SQLite with seed data."""

from __future__ import annotations

import sqlite3

import pytest


SEED_SCHEMA = """
PRAGMA foreign_keys = ON;

CREATE TABLE civ_civilizations (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE,
    player_name TEXT,
    discord_channel_id TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE turn_raw_messages (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    discord_message_id TEXT UNIQUE NOT NULL,
    discord_channel_id TEXT NOT NULL,
    author_id TEXT NOT NULL,
    author_name TEXT NOT NULL,
    content TEXT NOT NULL,
    timestamp TEXT NOT NULL,
    attachments TEXT,
    fetched_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE turn_turns (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    civ_id INTEGER NOT NULL REFERENCES civ_civilizations(id),
    turn_number INTEGER NOT NULL,
    title TEXT,
    summary TEXT,
    detailed_summary TEXT,
    key_events TEXT,
    choices_made TEXT,
    raw_message_ids TEXT NOT NULL,
    turn_type TEXT NOT NULL DEFAULT 'standard',
    game_date_start TEXT,
    game_date_end TEXT,
    technologies TEXT,
    resources TEXT,
    beliefs TEXT,
    geography TEXT,
    choices_proposed TEXT,
    media_links TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    processed_at TEXT,
    UNIQUE(civ_id, turn_number)
);

CREATE TABLE turn_segments (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    turn_id INTEGER NOT NULL REFERENCES turn_turns(id),
    segment_order INTEGER NOT NULL,
    segment_type TEXT NOT NULL,
    content TEXT NOT NULL,
    UNIQUE(turn_id, segment_order)
);

CREATE TABLE entity_entities (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    canonical_name TEXT NOT NULL,
    entity_type TEXT NOT NULL,
    civ_id INTEGER REFERENCES civ_civilizations(id),
    description TEXT,
    history TEXT,
    first_seen_turn INTEGER REFERENCES turn_turns(id),
    last_seen_turn INTEGER REFERENCES turn_turns(id),
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE(canonical_name, civ_id)
);

CREATE TABLE entity_aliases (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_id INTEGER NOT NULL REFERENCES entity_entities(id) ON DELETE CASCADE,
    alias TEXT NOT NULL,
    UNIQUE(entity_id, alias)
);

CREATE TABLE entity_mentions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_id INTEGER NOT NULL REFERENCES entity_entities(id) ON DELETE CASCADE,
    turn_id INTEGER NOT NULL REFERENCES turn_turns(id),
    segment_id INTEGER REFERENCES turn_segments(id),
    mention_text TEXT NOT NULL,
    context TEXT
);

CREATE TABLE entity_relations (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    source_entity_id INTEGER NOT NULL REFERENCES entity_entities(id) ON DELETE CASCADE,
    target_entity_id INTEGER NOT NULL REFERENCES entity_entities(id) ON DELETE CASCADE,
    relation_type TEXT NOT NULL,
    description TEXT,
    turn_id INTEGER REFERENCES turn_turns(id),
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE pipeline_runs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    started_at TEXT NOT NULL DEFAULT (datetime('now')),
    completed_at TEXT,
    status TEXT NOT NULL DEFAULT 'running',
    messages_processed INTEGER DEFAULT 0,
    turns_created INTEGER DEFAULT 0,
    entities_extracted INTEGER DEFAULT 0,
    error_message TEXT
);
"""

SEED_DATA = """
INSERT INTO civ_civilizations (name, player_name) VALUES
    ('Civilisation de la Jonction', 'Tessel'),
    ('Masques de Sel', 'PlayerB');

INSERT INTO turn_turns (civ_id, turn_number, title, summary, raw_message_ids, turn_type, game_date_start, technologies, resources, beliefs, geography, choices_proposed, choices_made) VALUES
    (1, 1, 'Fondation', 'Les quatre castes fondent la cite au croisement de deux routes.', '[]', 'standard', 'An 1', NULL, '["Poisson","Bois"]', '["Culte des Quatre Vents"]', '["Croisement des deux routes"]', NULL, NULL),
    (1, 2, 'Premier Contact', 'Les eclaireurs rapportent une presence etrangere.', '[]', 'first_contact', 'An 5', NULL, NULL, NULL, NULL, '["Envoyer une delegation diplomatique","Renforcer les defenses"]', '["Envoyer une delegation diplomatique"]'),
    (1, 3, 'Decouverte des Mines', 'Exploration des mines oubliees revele la pierre chantante.', '[]', 'standard', 'An 8', '["Pierre Chantante"]', NULL, NULL, '["Mines Oubliees"]', '["Explorer les mines","Ignorer les mines"]', '["Explorer les mines"]'),
    (2, 1, 'Depart Maritime', 'Les Masques de Sel prennent la mer pour explorer.', '[]', 'standard', 'An 1', '["Navigation"]', '["Bois","Poisson"]', NULL, '["Cote maritime"]', NULL, NULL);

INSERT INTO turn_segments (turn_id, segment_order, segment_type, content) VALUES
    (1, 1, 'narrative', 'Au Croisement des deux routes, quatre castes se reunissent pour fonder une nouvelle civilisation.'),
    (1, 2, 'description', 'Les castes sont: Aube, Givre, Onde, et Dune. Chacune apporte un savoir unique.'),
    (2, 1, 'narrative', 'Des eclaireurs de la Caste de l Aube rapportent des voiles etrangeres sur la mer.'),
    (2, 2, 'choice', 'Faut-il envoyer une delegation diplomatique ou renforcer les defenses?'),
    (3, 1, 'narrative', 'L expedition vers les mines oubliees decouvre une substance remarquable: la pierre chantante.'),
    (3, 2, 'consequence', 'La technologie de la pierre chantante est maintenant disponible.'),
    (4, 1, 'narrative', 'Les Masques de Sel construisent des navires et prennent la mer.');

INSERT INTO entity_entities (canonical_name, entity_type, civ_id, description, history, first_seen_turn, last_seen_turn) VALUES
    ('Pierre Chantante', 'technology', 1, 'Pierre qui s assouplit quand on la chante', '["Decouverte lors de l expedition aux mines oubliees"]', 3, 3),
    ('Caste de l Aube', 'institution', 1, 'Une des quatre castes fondatrices', NULL, 1, 2),
    ('Caste du Givre', 'institution', 1, 'Une des quatre castes fondatrices', NULL, 1, 1),
    ('Mines Oubliees', 'place', 1, 'Site archeologique pre-civilisation', NULL, 3, 3),
    ('Masques de Sel', 'institution', 2, 'Civilisation maritime etrangere', NULL, 2, 2);

INSERT INTO entity_aliases (entity_id, alias) VALUES
    (1, 'pierre'),
    (1, 'singing stone'),
    (2, 'caste aube'),
    (5, 'MdS');

INSERT INTO entity_mentions (entity_id, turn_id, segment_id, mention_text, context) VALUES
    (1, 3, 5, 'pierre chantante', 'decouvre une substance remarquable: la pierre chantante'),
    (1, 3, 6, 'pierre chantante', 'La technologie de la pierre chantante est maintenant disponible'),
    (2, 1, 1, 'castes', 'quatre castes se reunissent pour fonder'),
    (2, 2, 3, 'Caste de l Aube', 'Des eclaireurs de la Caste de l Aube'),
    (3, 1, 2, 'Givre', 'Les castes sont: Aube, Givre'),
    (4, 3, 5, 'mines oubliees', 'L expedition vers les mines oubliees'),
    (5, 2, 3, 'voiles etrangeres', 'des voiles etrangeres sur la mer');

INSERT INTO entity_relations (source_entity_id, target_entity_id, relation_type, turn_id) VALUES
    (1, 4, 'discovered_at', 3),
    (2, 1, 'member_of', 1);
"""


@pytest.fixture
def db():
    """Create an in-memory SQLite database with seed data and row_factory."""
    conn = sqlite3.connect(":memory:")
    conn.row_factory = sqlite3.Row
    conn.executescript(SEED_SCHEMA)
    conn.executescript(SEED_DATA)
    yield conn
    conn.close()
