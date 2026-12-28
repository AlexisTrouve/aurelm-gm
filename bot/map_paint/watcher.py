"""Keeps the painted backgrounds in step with the cells, while the bot runs.

HOW: every few seconds, compare each map's cells with the ones its background shows.
Reading the base, rather than being told, covers every way a cell changes: the app's
editor, the agent's tools, a world import. A map is painted once its cells have been
quiet for a moment, one map at a time, so a series of edits makes one painting.

A failed painting is not tried again for the same cells, unless the GM asks for it.
"""
from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import sqlite3
import subprocess
import sys
import time
from collections.abc import Awaitable, Callable
from contextlib import closing
from pathlib import Path

from . import store
from .facts import active_pack, pack_digest, read_facts

log = logging.getLogger(__name__)

_ROOT = Path(__file__).resolve().parents[2]  # where `bot` is importable from
_TIMEOUT_S = 900


async def run_worker(db_path: str, map_id: int) -> bool:
    """Paint in a child process. False when it failed, whatever the reason."""
    flags = 0
    if sys.platform == "win32":
        # No console window over the app, and the GM's machine stays responsive.
        flags = subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS
    proc = await asyncio.create_subprocess_exec(
        sys.executable, "-m", "bot.map_paint.worker", "--db", str(Path(db_path).resolve()),
        "--map-id", str(map_id), "--stop-with-parent",
        cwd=_ROOT, creationflags=flags, stdin=subprocess.PIPE,
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    try:
        async with asyncio.timeout(_TIMEOUT_S):
            # Not communicate(): it closes stdin, which tells the worker to stop.
            errors = await proc.stderr.read()
            code = await proc.wait()
    except TimeoutError:
        log.error("painting of map %s stopped after %d s", map_id, _TIMEOUT_S)
        return False
    finally:
        if proc.returncode is None:
            proc.kill()
    if code:
        log.error("painting of map %s failed (%s): %s", map_id, code,
                  errors.decode("utf-8", "replace").strip())
    return code == 0


class PaintWatcher:
    """One per bot. `db_path` is a function: the app can switch database at any time."""

    def __init__(self, db_path: Callable[[], str], *, poll: float = 3.0, quiet: float = 5.0,
                 paint: Callable[[str, int], Awaitable[bool]] = run_worker):
        self._db_path, self._poll, self._quiet, self._paint = db_path, poll, quiet, paint
        self._pack: str | None = None
        self._look_s = 0.0  # how long the last look took
        self._seen: dict[tuple[str, int], tuple[str, str]] = {}      # map: raw rows, fingerprint
        self._waiting: dict[tuple[str, int], tuple[str, float]] = {}  # map: fingerprint, since

    async def run(self) -> None:
        while True:
            try:
                await self.step()
            except Exception:  # a locked or half-migrated base: the next round tries again
                log.exception("map painting: check failed")
            # A huge map takes a while to read: never spend more than 5 % on it.
            await asyncio.sleep(max(self._poll, 20 * self._look_s))

    async def step(self) -> None:
        """One round: look at every map, paint the first one that is due."""
        db_path = self._db_path()
        started = time.monotonic()
        due = await asyncio.to_thread(self._look, db_path)
        self._look_s = time.monotonic() - started
        if due is None:
            return
        map_id, fingerprint = due
        log.info("painting the background of map %s", map_id)
        await asyncio.to_thread(store.set_status, db_path, map_id, "painting")
        if await self._paint(db_path, map_id):
            log.info("map %s painted in %.0f s", map_id, time.monotonic() - started)
        else:
            await asyncio.to_thread(store.set_status, db_path, map_id, "failed", fingerprint)

    def _look(self, db_path: str) -> tuple[int, str] | None:
        if self._pack is None:
            self._pack = pack_digest(active_pack())
        with closing(store.connect(db_path)) as conn:
            # The GM's own image wins: such a map is not painted at all.
            maps = conn.execute(
                "SELECT m.id, p.status, p.fingerprint, p.image_path FROM map_maps m "
                "LEFT JOIN map_paintings p ON p.map_id = m.id "
                "WHERE COALESCE(m.image_path, '') = '' "
                "AND EXISTS (SELECT 1 FROM map_cells c WHERE c.map_id = m.id) "
                "ORDER BY m.parent_map_id NOT NULL, m.id").fetchall()
            for map_id, status, painted, image in maps:
                current = self._fingerprint(conn, db_path, map_id)
                shown = image is not None and (Path(db_path).parent / image).is_file()
                key = (db_path, map_id)
                if painted == current and (status == "failed" or (status == "ready" and shown)):
                    self._waiting.pop(key, None)
                    continue
                if status == "requested" or self._is_quiet(key, current):
                    self._waiting.pop(key, None)
                    return map_id, current
        return None

    def _is_quiet(self, key: tuple[str, int], fingerprint: str) -> bool:
        before, since = self._waiting.get(key, (None, 0.0))
        now = time.monotonic()
        if before != fingerprint:
            self._waiting[key] = (fingerprint, now)
            since = now
        return now - since >= self._quiet

    def _fingerprint(self, conn: sqlite3.Connection, db_path: str, map_id: int) -> str:
        """Fingerprint of a map as it is now. Its rows are only decoded when they changed."""
        h = hashlib.md5(repr(conn.execute(
            "SELECT grid_type, grid_cols, grid_rows, metadata FROM map_maps WHERE id = ?",
            (map_id,)).fetchone()).encode())
        for row in conn.execute("SELECT q, r, terrain_type, metadata FROM map_cells "
                                "WHERE map_id = ? ORDER BY r, q", (map_id,)):
            h.update(repr(row).encode())
        raw = h.hexdigest()
        known = self._seen.get((db_path, map_id))
        if known and known[0] == raw:
            return known[1]
        try:
            fingerprint = read_facts(conn, map_id).fingerprint(self._pack)
        except (json.JSONDecodeError, TypeError, ValueError) as e:
            # Broken cells still get an identity: the painter will fail on them, once.
            log.warning("map %s: unreadable cells (%s)", map_id, e)
            fingerprint = f"unreadable-{raw}"
        self._seen[db_path, map_id] = (raw, fingerprint)
        return fingerprint
