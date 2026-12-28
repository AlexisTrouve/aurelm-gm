# Painted map backgrounds

When a map has cells but no image chosen by the GM, the bot paints its background from
the cells, and repaints it when they change. No image model and no network: the drawings
come from an asset pack shipped with the bot.

## Flow

```
cells change (app editor, agent tool, world import)
   -> watcher.py   every 3 s: fingerprint of each map vs the one its background shows;
                   waits until the cells have been quiet for 5 s, one map at a time
   -> worker.py    a child process (low priority): facts -> cells -> painter -> store
   -> map_paintings row + maps/peintes/<database>/carte-<map>-<fingerprint>.jpg
   -> the app      polls the row every 2 s (mapBackgroundProvider) and swaps the image
```

- **The GM's image is `map_maps.image_path`, and the painter never writes it.** His image
  wins; clearing it brings the painting back (the brush button of the editor).
- **A failure keeps the previous background.** The file is written aside, renamed once
  complete, then recorded. A failed map is not tried again for the same cells: the app
  shows "Réessayer", which sets `status = 'requested'`.
- **An interrupted painting** (`status = 'painting'` when the bot starts) starts again.
- **A terrain picked by the GM** in the editor is marked `terrain_source: "gm"` in the
  cell's metadata: it then beats the biome, altitude and climate of an imported world.

## Properties to preserve

- **Same cells + same pack = same image.** Noise fields and rivers draw from generators
  named after their use (`raster.Noise.rng`), never from a shared one.
- **A changed cell only changes its surroundings** (about 7 cell units), to the last bit.
  Hence no running sums in the blur, and draws attached to a spot whether it is used or not.
- **The image has the exact proportions of the app's grid** (`geometry.py` mirrors
  `gui/lib/utils/grid_geometry.dart`; a test compares them).

If you change how the same cells are drawn, raise `PAINTER_VERSION` (`facts.py`): existing
backgrounds are then repainted.

## Size and cost

At most 8 Mpx and 8192 px a side; one cell unit is at most 48 px. Below 14 px per cell,
drawings stop shrinking and one tree stands for several cells.
Measured on an i7-3770: 40x30 in 16-19 s, 120x90 in 24 s, 1.0-1.2 GB at the peak, 4-5 MB
per background.

## Biome -> drawing

`rules.py` matches keywords in the biome name, then in the terrain type, and corrects with
the temperature when it is known (snow, tundra, sea ice, snowy conifers). A name no rule
knows is painted as grass.

## Asset packs

`bot/map_paint/packs/ACTIVE` names the folder in use. A pack is image sheets and a
`manifest.json`:

| Key | Meaning |
|---|---|
| `format` | manifest format, 1 |
| `name`, `version` | for humans; any change of the files repaints the maps |
| `sheets[].kind` | `grounds` (opaque textures) or `sprites` (drawings on magenta `#FF00FF`) |
| `sheets[].columns`, `rows`, `roles` | how the sheet is cut, and the role of each tile, row by row. A repeated role = variants |
| `grounds.<role>.span` | width of the texture on the map, in cells |
| `sprites.<role>.width` | width of the drawing on the map, in cells |
| `tint` (both) | optional RGB multipliers |

Use lossless sheets for sprites (a lossy magenta edge leaves a pink fringe).

Ground roles: `grass`* `sea`* `dry` `scrub` `sand` `marsh` `tundra` `snow` `ice` `pack_ice`
`rock` `lava`. Drawing roles: `temperate` `tropical` `mangrove` `conifer` `conifer_snow`
`bush` `tundra_bush` `ice_block` `hill` `low` `peak` `snow` and their `_range` forms (wide
massifs). `*` = required; another missing role uses the nearest one (`pack.py`).

To try a pack: `python -m bot.map_paint.worker --db copy.db --map-id 1`.
