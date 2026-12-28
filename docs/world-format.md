# World format

Aurelm can import a world made by a map generator. No generator is distributed with it: this page
describes the files to produce. `bot/world_reader.py` reads them, `bot/map_ingestion.py` stores
them, and `bot/tests/fixtures/world_fixture.py` writes a small complete example.

```bash
python -m bot --db game.db --migrate-only
python -m bot.map_ingestion --db game.db --world my.world --map-name "Terre" --window 100,50,96,64
```

`--window x,y,w,h` keeps a part of the world. Importing the same map name again replaces its
cells.

## Folder

```
my.world/
  manifest.json
  chunks/c_<x>_<y>_0.gmvc
  biomes.json  terrain_types.json  elements.json     (optional name tables)
```

## manifest.json

| Key | Content |
|---|---|
| `formatVersion` | 1 |
| `coordinate.bounds` | `min` and `max` cells, `max` included |
| `coordinate.chunkDims` | cells per chunk, `[width, height]` |
| `fields` | ordered list of `{name, encoding}`: `float32`, `unorm8`, `unorm16`, or `uint` / `int` with `bits` (8, 16 or 32), `scale`, `offset` |
| `producer` | the world itself: `seed`, `grid` (`width`, `height`, `cell_km`), `topology` (`wrap_x`, `clamp_y`), `elevation.sea_level_value`, `thresholds`, `resources` |

A separate `world.json` is read when `producer` is absent.

## Chunk

Little-endian, not compressed:

| Type | Value |
|---|---|
| 4 bytes | `GMVC` |
| uint16 | version, 1 |
| int32, int32, int16 | chunk **index** in x, y, z (not the first cell) |
| uint32 | number of cells |
| uint16 | number of fields, as in the manifest |
| bytes | mask of the fields present, one bit each |
| uint8 | compression, 0 |
| arrays | one contiguous array per present field, row by row |

## Fields Aurelm knows

All are optional; an absent field is simply missing from the map.

| Field | Meaning |
|---|---|
| `elevation`, `temperature` | metres, degrees Celsius |
| `biome`, `terrain_type` | index in the name tables, 0 = none |
| `lake_depth`, `flow_accum` | compared with `thresholds` to tell lakes and rivers |
| `res_<name>` | density of a resource, on the log scale described in `resources` |
| `element_count`, `element_0` to `element_7` | what makes the province special |
| `budget` | sum of the points of these elements |
| `soil_type`, `soil_depth`, `forest_density`, `humidity` | used to rank places to settle |

A name table is a list of `{id, name, ...}`, wrapped under its own name (`{"biomes": [...]}`) or
not. An element also has `display_name`, `category`, `family` (`deposit`, `landmark` or
`constraint`), `formation_type`, `points` (positive or negative) and `hidden_level` (0 = visible).
