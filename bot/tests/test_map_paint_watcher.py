"""When a background is painted, and what a failure leaves behind."""
from __future__ import annotations

import asyncio
import sqlite3
from pathlib import Path

import pytest
from PIL import Image

from bot.map_paint import store
from bot.map_paint.facts import active_pack, pack_digest, read_facts
from bot.map_paint.watcher import PaintWatcher, run_worker
from bot.tests.map_paint_world import change_cell, make_world


def row(db: str):
    conn = sqlite3.connect(db)
    try:
        return conn.execute("SELECT status, image_path, fingerprint FROM map_paintings").fetchone()
    finally:
        conn.close()


def sql(db: str, statement: str, *args) -> None:
    conn = sqlite3.connect(db)
    conn.execute(statement, args)
    conn.commit()
    conn.close()


class FakePainter:
    """Publishes a one-colour image, through the real store."""

    def __init__(self, ok: bool = True):
        self.ok, self.calls = ok, 0

    async def __call__(self, db: str, map_id: int) -> bool:
        self.calls += 1
        if self.ok:
            conn = sqlite3.connect(db)
            fingerprint = read_facts(conn, map_id).fingerprint(pack_digest(active_pack()))
            conn.close()
            store.publish(db, map_id, fingerprint, Image.new("RGB", (8, 8)))
        return self.ok


@pytest.fixture()
def db(tmp_path):
    return make_world(tmp_path / "a.db")


@pytest.mark.asyncio
async def test_paints_once_then_only_when_the_cells_change(db):
    paint = FakePainter()
    w = PaintWatcher(lambda: db, quiet=0, paint=paint)
    for _ in range(3):
        await w.step()
    assert paint.calls == 1
    status, image, _ = row(db)
    assert status == "ready" and (Path(db).parent / image).is_file()

    change_cell(db, 8, 9, "desert", biome="hot_desert")
    for _ in range(3):
        await w.step()
    assert paint.calls == 2
    assert row(db)[1] != image, "a new name: the app caches images by path"
    assert (Path(db).parent / image).is_file(), "the app may still be reading it"


@pytest.mark.asyncio
async def test_a_series_of_edits_makes_one_painting(db):
    paint = FakePainter()
    w = PaintWatcher(lambda: db, quiet=.4, paint=paint)
    for q in range(5, 12):
        change_cell(db, q, 9, "desert", biome="hot_desert")
        await w.step()
        await asyncio.sleep(.1)
    assert paint.calls == 0, "still editing"
    await asyncio.sleep(.5)
    await w.step()
    await w.step()
    assert paint.calls == 1


@pytest.mark.asyncio
async def test_the_gm_image_is_never_touched(db):
    sql(db, "UPDATE map_maps SET image_path = 'maps/mienne.png'")
    paint = FakePainter()
    w = PaintWatcher(lambda: db, quiet=0, paint=paint)
    await w.step()
    assert paint.calls == 0

    # Chosen while a painting was under way: it still wins.
    await paint(db, 1)
    conn = sqlite3.connect(db)
    assert conn.execute("SELECT image_path FROM map_maps").fetchone() == ("maps/mienne.png",)
    conn.close()

    # Given up: the painted background is there, up to date, with nothing to redo.
    sql(db, "UPDATE map_maps SET image_path = NULL")
    await w.step()
    assert paint.calls == 1 and row(db)[0] == "ready"


@pytest.mark.asyncio
async def test_a_failure_keeps_the_old_background_and_is_not_repeated(db):
    paint = FakePainter()
    w = PaintWatcher(lambda: db, quiet=0, paint=paint)
    await w.step()
    _, good, _ = row(db)

    paint.ok = False
    change_cell(db, 8, 9, "desert", biome="hot_desert")
    for _ in range(4):
        await w.step()
    assert paint.calls == 2, "one try for these cells"
    status, image, _ = row(db)
    assert (status, image) == ("failed", good) and (Path(db).parent / good).is_file()

    paint.ok = True
    sql(db, "UPDATE map_paintings SET status = 'requested'")  # the app's "try again"
    # At once: he asked, so there is no edit to wait for.
    await PaintWatcher(lambda: db, quiet=60, paint=paint).step()
    assert row(db)[0] == "ready" and row(db)[1] != good


@pytest.mark.asyncio
async def test_an_interrupted_painting_starts_again(db):
    store.set_status(db, 1, "painting")  # what a bot killed half-way leaves
    paint = FakePainter()
    await PaintWatcher(lambda: db, quiet=0, paint=paint).step()
    assert paint.calls == 1 and row(db)[0] == "ready"


@pytest.mark.asyncio
async def test_a_lost_file_is_painted_again(db):
    paint = FakePainter()
    w = PaintWatcher(lambda: db, quiet=0, paint=paint)
    await w.step()
    (Path(db).parent / row(db)[1]).unlink()
    await w.step()
    assert paint.calls == 2


@pytest.mark.asyncio
async def test_maps_without_cells_are_left_alone(db):
    sql(db, "DELETE FROM map_cells")
    paint = FakePainter()
    await PaintWatcher(lambda: db, quiet=0, paint=paint).step()
    assert paint.calls == 0 and row(db) is None


def test_a_half_written_image_is_never_shown(db):
    store.publish(db, 1, "a" * 64, Image.new("RGB", (8, 8)))
    before = row(db)

    class DiskFull:
        def save(self, file, *args, **kwargs):
            file.write(b"half")
            raise OSError("no space left")

    with pytest.raises(OSError):
        store.publish(db, 1, "b" * 64, DiskFull())
    assert row(db) == before
    assert not list(Path(db).parent.glob("maps/**/carte-1-bbb*.jpg"))


def test_old_files_go_and_other_databases_keep_theirs(db, tmp_path):
    other = make_world(tmp_path / "b.db")
    theirs = store.publish(other, 1, "f" * 64, Image.new("RGB", (8, 8)))
    files = [store.publish(db, 1, c * 64, Image.new("RGB", (8, 8))) for c in "abc"]
    assert [f.exists() for f in files] == [False, True, True] and theirs.exists()
    with Image.open(files[-1]) as im:
        assert im.info["comment"].decode() == store.COMMENT


@pytest.mark.asyncio
async def test_the_real_worker_paints_and_the_loop_stays_free(db):
    beats = 0

    async def heart():
        nonlocal beats
        while True:
            await asyncio.sleep(.05)
            beats += 1

    task = asyncio.create_task(heart())
    started = asyncio.get_running_loop().time()
    assert await run_worker(db, 1) is True
    elapsed = asyncio.get_running_loop().time() - started
    task.cancel()
    status, image, _ = row(db)
    assert status == "ready"
    with Image.open(Path(db).parent / image) as im:
        im.load()  # complete, not only named
    assert beats > elapsed / .05 * .5, "the chat would have frozen while painting"


@pytest.mark.asyncio
async def test_the_real_worker_reports_broken_cells(db):
    sql(db, "UPDATE map_cells SET metadata = '{broken' WHERE q = 8 AND r = 9")
    w = PaintWatcher(lambda: db, quiet=0)
    await w.step()
    assert row(db)[0] == "failed" and row(db)[1] is None
