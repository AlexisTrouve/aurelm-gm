"""Painted backgrounds: their files, and their rows in `map_paintings`.

Two rules protect the GM. `map_maps.image_path`, his own image, is never written here.
And a painting only becomes the background once its file is complete: until then, and
whenever something fails, the previous one stays.

Files: `<database folder>/maps/peintes/<database name>/carte-<map id>-<fingerprint>.jpg`.
A folder per database, because two databases side by side both have a map 1. A name per
fingerprint, because the app caches images by path.
"""
from __future__ import annotations

import os
import sqlite3
from contextlib import closing
from pathlib import Path

COMMENT = "Carte peinte par Aurelm"  # readable in the file's properties


def connect(db_path: str) -> sqlite3.Connection:
    conn = sqlite3.connect(db_path, timeout=30)
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


def set_status(db_path: str, map_id: int, status: str, fingerprint: str | None = None) -> None:
    """Record a step. The image already painted is left alone, whatever happens."""
    with closing(connect(db_path)) as conn, conn:
        conn.execute(
            # From map_maps, so that a map deleted meanwhile leaves no row behind.
            "INSERT INTO map_paintings (map_id, status, fingerprint) "
            "SELECT id, ?2, ?3 FROM map_maps WHERE id = ?1 "
            "ON CONFLICT (map_id) DO UPDATE SET status = ?2, "
            "fingerprint = COALESCE(?3, fingerprint), updated_at = datetime('now')",
            (map_id, status, fingerprint))


def publish(db_path: str, map_id: int, fingerprint: str, image) -> Path:
    """Write a painting (a Pillow image), then make it the background of its map."""
    root = Path(db_path).parent
    folder = root / "maps" / "peintes" / Path(db_path).stem
    folder.mkdir(parents=True, exist_ok=True)
    final = folder / f"carte-{map_id}-{fingerprint[:16]}.jpg"
    part = final.with_suffix(".part")
    with open(part, "wb") as f:
        image.save(f, "JPEG", quality=92, subsampling=0, comment=COMMENT)
        f.flush()
        os.fsync(f.fileno())  # a power cut must not leave a named but empty file
    os.replace(part, final)

    with closing(connect(db_path)) as conn, conn:
        old = conn.execute("SELECT image_path FROM map_paintings WHERE map_id = ?",
                           (map_id,)).fetchone()
        conn.execute(
            "INSERT INTO map_paintings (map_id, image_path, fingerprint, status) "
            "SELECT id, ?2, ?3, 'ready' FROM map_maps WHERE id = ?1 "
            "ON CONFLICT (map_id) DO UPDATE SET image_path = ?2, fingerprint = ?3, "
            "status = 'ready', updated_at = datetime('now')",
            (map_id, final.relative_to(root).as_posix(), fingerprint))
        maps = {row[0] for row in conn.execute("SELECT id FROM map_maps")}
    # The previous painting stays one more round: the app may be about to read it.
    keep = {final.name, Path(old[0]).name if old and old[0] else ""}
    _tidy(folder, map_id, maps, keep)
    return final


def _tidy(folder: Path, map_id: int, maps: set[int], keep: set[str]) -> None:
    for file in folder.glob("carte-*-*"):
        owner = int(file.name.split("-")[1])
        if owner not in maps or (owner == map_id and file.name not in keep):
            try:
                file.unlink()
            except OSError:
                pass  # still open in the app (Windows): next time
