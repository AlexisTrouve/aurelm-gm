-- Migration 047: the map backgrounds painted by Aurelm (bot/map_paint).
-- WHY a table of its own and not map_maps.image_path: that column is the image CHOSEN BY
-- THE GM. The painter never writes it, so it cannot replace his image, and clearing it
-- brings the painting back.
-- image_path: last complete painting, relative to the database folder. It stays when a
-- later painting fails.
-- fingerprint: the cells + pack + painter version of that painting, or of the attempt
-- that failed (never retried by itself for the same cells).
-- status: 'painting', 'ready', 'failed', or 'requested' (the GM asks for a new try).
-- Mirrored in gui/lib/data/database.dart (_ensureMigrations).

CREATE TABLE IF NOT EXISTS map_paintings (
    map_id      INTEGER PRIMARY KEY REFERENCES map_maps(id) ON DELETE CASCADE,
    image_path  TEXT,
    fingerprint TEXT,
    status      TEXT    NOT NULL,
    updated_at  TEXT    NOT NULL DEFAULT (datetime('now'))
);
