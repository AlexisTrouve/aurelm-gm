"""Aurelm's map painter: a map background made from the cells of the database.

WHAT: `painter.paint` turns the cells of one map into an image, with the drawings of an
asset pack (`packs/`). `watcher` keeps the painted backgrounds up to date while the bot
runs; `worker` is the process that paints one of them.

WHY: the GM's map must follow the world by itself, offline, without an image model.
The pack was drawn once; the painter only places its pieces.

RULES it lives by (see docs/map-painting.md):
- same cells + same pack = same image, and one changed cell only changes its surroundings;
- the GM's own image (`map_maps.image_path`) is never written; paintings live in
  `map_paintings`;
- nothing here is imported by the bot's request path: numpy and Pillow load in the worker.
"""
