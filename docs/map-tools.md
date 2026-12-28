# Map tools

How the agent reads and changes a map (`bot/tools.py`, `bot/map_seeding.py`, `bot/map_events.py`).

## Rules

1. **The model never handles coordinates.** Language models are poor at raw geometry. It names a
   place: a civilization's seat, an entity, a landmark, a direction, or the rank of a proposal.
   The code finds the cells, neighbours and distances. `getCell` and `getCellHistory` are the
   exception, for following up on a cell already known.
2. **Reading returns descriptions**, not a dump of cells.
3. **A change is an act of the story**: it is checked (no city in the ocean), applied, written in
   `map_cell_events`, and the new local state is returned.

## Reading

| Tool | Answers |
|---|---|
| `getMaps`, `getMapOverview` | which maps exist, what is on one |
| `groundCivTerrain` | the land around a civilization's seat, with recent events |
| `getTerritory` | the provinces a civilization controls |
| `findEntityOnMap` | where an entity is |
| `findNearest` | the nearest resource, biome, water or relief |
| `whatIsBetween` | what separates two civilizations |
| `proposeSpawnPositions` | ranked places to settle |
| `getCell`, `getCellHistory` | one cell, and what happened there |

## Writing

| Tool | Does |
|---|---|
| `foundSettlement` | puts a city and takes control of the cell |
| `expandTerritory`, `cedeTerritory` | takes provinces, or gives them to another civilization |
| `moveEntity` | moves an entity's pawn |
| `recordEvent`, `annotate` | writes an event or a note on a cell |
| `discoverAround` | reveals provinces to a civilization; the only one that writes no event |

An event belongs to a turn: `turnNumber` if given (refused when that turn does not exist),
otherwise the latest turn of the civilization concerned, otherwise the latest turn of the
database.

`gameTime` is something else: a year in the game, supplied by the caller. `sinceGameTime` then
hides older events.

## Fog of war

`groundCivTerrain(fog=true)` describes only the provinces the civilization has discovered and
counts the others. Inside a province, an element has a `hidden_level`: `maxHiddenLevel` tells how
deep the civilization can prospect, and deeper elements are counted without being named. Aurelm
does not know what a technology allows; the caller chooses the depth. Without fog, everything is
shown.

## One turn, one transaction

A program that imports `bot.tools` can bracket a turn with `begin_turn`, `commit_turn` and
`abort_turn`: map changes are then kept or dropped together. These functions are not offered to
the model.

Importing a generated world is a separate command, see [world-format.md](world-format.md).
