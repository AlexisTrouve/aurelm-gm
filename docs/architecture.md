# Architecture

## Processes and data

```
Flutter desktop app (gui/)  -- starts -->  Python bot (bot/), HTTP on 127.0.0.1:8473
      |                                       |-- Discord gateway (discord.py)
      |                                       |-- chat agent --> OpenAI-compatible service
      |                                       |-- pipeline   --> Ollama, OpenRouter or same service
      |                                       '-- map painter (child process)
      '---------------- SQLite file (database/) ----------------'
                               |
        wiki/ (MkDocs pages)   exporters/ (images, glossaries)   mcp-server/ (read-only tools)
```

One SQLite file holds a game. The app reads and writes it directly (notes, favourites, map
editing, corrections) and asks the bot for everything that needs Python: synchronisation, chat,
trash.

The bot owns the schema. It applies the numbered files of `database/migrations/` at startup, by
set membership: a file runs if its name is not recorded yet, whatever its number.
`python -m bot --db game.db --migrate-only` does only that. The app creates the few tables it
needs by itself (`gui/lib/data/database.dart`, `_ensureMigrations`), because it can open an old
file before the bot runs.

## Pipeline

`pipeline/pipeline/runner.py` chains the stages; it prints the numbers below.

| Stage | Module | Does |
|---|---|---|
| 1-2 | `db.py` | open the database, register the civilization |
| 2.5 | `novel_seed.py` | documents only: seed the cast from a table of names |
| 3 | `loader.py`, `document_loader.py` | read Markdown turns, or a corpus of documents |
| 4-5 | `ingestion.py`, `chunker.py` | fetch new messages, find turn boundaries |
| 6 | `classifier.py`, `fact_extractor.py`, `entity_filter.py`, `summarizer.py` | per turn: segments, entities and facts, noise filter, summary |
| 6.5 | `turn_preanalysis.py` | what is new in the turn, the player's strategy |
| 7 | `subject_extractor.py` | open threads between GM and player, and what resolves them |
| 8 | `entity_profiler.py` | descriptions, tags, relations |
| 8.5 | `civ_relation_profiler.py` | what each civilization thinks of the others |
| 9 | `alias_resolver.py` | merge entities that are the same under two names |
| 10 | `wiki/generate.py` | optional: Markdown pages for MkDocs |

It is incremental: a processed message is not processed again. With `--no-llm`, stages 7 to 9 do
nothing, no entity is extracted and summaries are the first sentences of the turn.

Prompts are versioned (`pipeline/pipeline/extraction_versions/`). A version can be compared with
another on your own reference file with `pipeline/scripts/benchmark.py`.

The GM is identified by configuration (`--gm-authors`, or `gm_authors` / `gm_discord_ids` in
`aurelm_config.json`). A Discord synchronisation refuses to run without one: guessing wrong would
swap GM and player text everywhere.

## Chat agent

`bot/agent.py` calls an OpenAI-compatible service with tools (`bot/tool_definitions.py`, run by
`bot/tools.py`). A request may use up to ten rounds of tools. The system prompt is rebuilt for
each request: the two files of `bot/prompts/`, the list of civilizations, the relevant notes of
the GM and the agent's own memories ([agent-memory.md](agent-memory.md)).

The agent can change data (entities, subjects, notes, relations, maps) when the GM asks. A
deletion moves the row and everything that depends on it to a trash table, from which it can be
restored. What the GM or the agent corrects is marked and later pipeline runs leave it alone.

The answer streams to the app as one JSON object per line.

## Other documents

- [generic-engine.md](generic-engine.md): the entity engine on something else than a game
- [agent-memory.md](agent-memory.md)
- [map-tools.md](map-tools.md), [world-format.md](world-format.md),
  [map-painting.md](map-painting.md), [map-terrain-autodetect.md](map-terrain-autodetect.md)
- [distribution.md](distribution.md): Windows installer, updates, activation codes
