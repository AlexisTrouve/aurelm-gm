-- Migration 046: the GM's own icons on the map.
-- One row replaces one built-in icon everywhere, by its file name without extension
-- (gui/assets/map_icons): 'battle', 'place_fort'... The image lives in the asset
-- library. Deleting it there brings the built-in icon back.
-- Mirrored in gui/lib/data/database.dart (_ensureMigrations).

CREATE TABLE IF NOT EXISTS map_icon_overrides (
    icon      TEXT    PRIMARY KEY,
    asset_id  INTEGER NOT NULL REFERENCES map_assets(id) ON DELETE CASCADE
);
