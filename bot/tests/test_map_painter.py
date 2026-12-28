"""The painting itself: repeatable, local, right place, never lost on a strange world."""
from __future__ import annotations

import sqlite3
from dataclasses import replace

import numpy as np
import pytest

from bot.map_paint import canvas
from bot.map_paint.cells import lay_out
from bot.map_paint.facts import active_pack, pack_digest, read_facts
from bot.map_paint.geometry import GridGeometry
from bot.map_paint.pack import AssetPack
from bot.map_paint.painter import paint
from bot.map_paint.rivers import river_chains
from bot.tests.map_paint_world import COLS, ROWS, change_cell, make_world


@pytest.fixture(scope="module")
def pack():
    return AssetPack(active_pack())


@pytest.fixture(autouse=True)
def small_images(monkeypatch):
    monkeypatch.setattr(canvas, "CELL_UNIT", 20.0)  # same steps, a fraction of the time


def facts_of(db: str):
    conn = sqlite3.connect(db)
    try:
        return read_facts(conn, 1)
    finally:
        conn.close()


def picture(db: str, pack) -> np.ndarray:
    return np.asarray(paint(lay_out(facts_of(db)), pack)).astype(int)


def cell_colour(img: np.ndarray, grid: str, q: int, r: int) -> np.ndarray:
    geo = canvas.fit_geometry(grid, COLS, ROWS)[0]
    x, y = (int(v) for v in geo.center(q, r))
    return img[y - 4:y + 5, x - 4:x + 5].mean((0, 1))


def test_same_cells_same_image(tmp_path, pack):
    a, b = make_world(tmp_path / "a.db"), make_world(tmp_path / "b.db")
    assert np.array_equal(picture(a, pack), picture(b, pack))


@pytest.mark.parametrize("change", [
    dict(terrain="desert", biome="hot_desert", elevation_m=200.0),
    dict(terrain="ocean", water={"is_ocean": True}, elevation_m=-50.0),
    dict(terrain="mountain", biome="alpine", elevation_m=3500.0),
    # A river adds draws of its own: they must not shift anyone else's.
    dict(terrain="plain", biome="grassland", elevation_m=200.0,
         water={"is_river": True, "river_catchment_km2": 300_000}),
])
def test_a_changed_cell_repaints_only_its_surroundings(tmp_path, pack, change):
    db = make_world(tmp_path / "a.db")
    before = picture(db, pack)
    change_cell(db, 10, 8, **change)
    after = picture(db, pack)
    ys, xs = np.nonzero((before != after).any(-1))
    assert len(xs), "the change must show"
    geo, unit = canvas.fit_geometry("square", COLS, ROWS)
    x, y = geo.center(10, 8)
    far = np.maximum(np.abs(xs - x), np.abs(ys - y)).max()
    assert far < 7 * unit, f"changed {far / unit:.1f} cell units away"


@pytest.mark.parametrize("grid", ["square", "hex"])
def test_land_and_sea_are_where_the_app_draws_the_cells(tmp_path, pack, grid):
    img = picture(make_world(tmp_path / "a.db", grid), pack)
    assert (img.shape[1], img.shape[0]) == canvas.fit_geometry(grid, COLS, ROWS)[0].image_size()
    for r in range(1, ROWS - 1):
        red, green, blue = cell_colour(img, grid, 1, r)
        assert blue > red + 30, f"cell (1, {r}) is sea"
    for r in (9, 10):
        for q in range(6, 12):
            red, green, blue = cell_colour(img, grid, q, r)
            assert green > blue + 25, f"cell ({q}, {r}) is grassland"


def test_an_unknown_biome_is_painted_as_plain_land(tmp_path, pack):
    known, strange = make_world(tmp_path / "a.db"), make_world(tmp_path / "b.db")
    for q in range(5, 12):
        change_cell(strange, q, 9, "xyzzy", biome="zorblax_of_qux", elevation_m=200.0, water={})
    assert np.array_equal(picture(known, pack), picture(strange, pack))


def test_cold_marsh_and_desert_have_their_own_ground(tmp_path, pack):
    db = make_world(tmp_path / "a.db")
    seen = {}
    for name, terrain, facts in [
            ("grass", "plain", dict(biome="grassland")),
            ("snow", "plain", dict(biome="cold_desert", temperature_c=-12)),
            ("ice", "ice", dict(biome="ice_sheet", temperature_c=-20)),
            ("tundra", "plain", dict(biome="tundra", temperature_c=-9)),
            ("sand", "desert", dict(biome="hot_desert", temperature_c=30)),
            ("marsh", "wetland", dict(biome="wetlands", temperature_c=20)),
            ("sea", "ocean", dict(water={"is_ocean": True}, temperature_c=20)),
            ("pack ice", "ocean", dict(water={"is_ocean": True}, temperature_c=-15))]:
        for q in range(6, 11):
            for r in range(8, 11):
                change_cell(db, q, r, terrain, **{"elevation_m": 200.0, "water": {}, **facts})
        # The heart of the patch rather than one spot: a drawing may stand on any spot.
        geo = canvas.fit_geometry("square", COLS, ROWS)[0]
        (x0, y0), (x1, y1) = geo.center(7, 9), geo.center(9, 9)
        seen[name] = picture(db, pack)[int(y0) - 12:int(y1) + 12, int(x0):int(x1)].mean((0, 1))
    names = list(seen)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            assert np.abs(seen[a] - seen[b]).max() > 12, f"{a} looks like {b}"


def test_a_map_with_one_cell_or_no_land_is_painted(tmp_path, pack):
    facts = facts_of(make_world(tmp_path / "a.db"))
    for cells in (facts.cells[:1], [c for c in facts.cells if c.sea], facts.cells[-1:]):
        assert paint(lay_out(replace(facts, cells=cells)), pack).size[0] > 0


def test_a_river_runs_to_the_sea(tmp_path):
    m = lay_out(facts_of(make_world(tmp_path / "a.db")))
    (chain,) = river_chains(m)
    assert chain[0] == (9, 7) and m.water[chain[-1][1], chain[-1][0]]


def test_what_does_not_show_does_not_repaint(tmp_path):
    """A label, an owner or a place kind leaves the fingerprint alone; a biome does not."""
    db = make_world(tmp_path / "a.db")
    digest = pack_digest(active_pack())
    first = facts_of(db).fingerprint(digest)
    conn = sqlite3.connect(db)
    conn.execute("UPDATE map_cells SET label = 'Bourg', "
                 "metadata = json_set(metadata, '$.place_kind', 'fort') WHERE q = 8 AND r = 9")
    conn.commit()
    assert facts_of(db).fingerprint(digest) == first
    change_cell(db, 8, 9, "desert", biome="hot_desert")
    assert facts_of(db).fingerprint(digest) != first
    assert facts_of(db).fingerprint("another pack") != facts_of(db).fingerprint(digest)


def test_a_terrain_picked_by_the_gm_beats_the_imported_facts(tmp_path):
    db = make_world(tmp_path / "a.db")
    imported = dict(biome="temperate_forest", elevation_m=200.0, temperature_c=-12, water={})
    change_cell(db, 8, 9, "desert", **imported)
    assert lay_out(facts_of(db)).ground[9, 8] != "sand"
    change_cell(db, 8, 9, "desert", terrain_source="gm", **imported)
    m = lay_out(facts_of(db))
    assert m.ground[9, 8] == "sand" and m.plants[9, 8] == ""
