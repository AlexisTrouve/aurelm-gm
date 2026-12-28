# Aurelm

Aurelm helps the game master (GM) of a long civilization role-playing game played on Discord. It
imports the turns written by the GM and the players, extracts what they contain (people, places,
technologies, open decisions, relations between civilizations) into one SQLite file, and lets the
GM browse it, correct it, draw it on a map and ask questions about it.

The interface, the prompts and the generated pages are in French. The code and this documentation
are in English.

## What is in the repository

| Folder | Content |
|---|---|
| `gui/` | Desktop app (Flutter, Windows): civilizations, entities, timeline, subjects, relation graph, map editor, chat, notes |
| `bot/` | Python process started by the app: local HTTP API, Discord import, chat agent, map painter |
| `pipeline/` | Extraction of the turns with a language model, stage by stage |
| `database/` | SQL migrations that build the schema |
| `wiki/` | Generates Markdown pages for MkDocs from a database |
| `exporters/` | Command line exports: relation graph (PNG, SVG), glossary, characters, history |
| `mcp-server/` | Read-only access to a database for MCP clients (TypeScript) |
| `aurelm/` | Python entry point for a program that imports Aurelm |
| `examples/` | Three invented turns, used by the tests and below |

[docs/architecture.md](docs/architecture.md) explains how they fit together.

Counted in the code: the agent has 40 tools (entries of `bot/tool_definitions.py`), the MCP server
15 (`server.tool` calls in `mcp-server/src/index.ts`), and the schema is built by 47 migrations
(files in `database/migrations/`).

## What stays on your machine, and what leaves it

- The database, the notes, the maps and the wiki are local files. The bot's HTTP API listens on
  `127.0.0.1` only.
- **Discord**: the bot reads the channels you configure. It writes only to answer someone who
  mentions it or sends it a private message.
- **Extraction**: local with Ollama. With OpenRouter, or another remote service, the text of the
  turns is sent to it.
- **Chat**: your questions, and the parts of the database the agent reads to answer them, are sent
  to the service you configure. It can be a local one.
- There is no telemetry. The app checks for updates only if it was compiled with an address for
  that; by default it has none.

In the app, keys and the Discord token are kept in the operating system's secure storage and given
to the bot through its environment. When you run the bot yourself, it reads environment variables
or `aurelm_config.json`, in clear.

## Try the pipeline without a model

Python 3.12. From the repository root:

```bash
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r bot/requirements.txt -r pipeline/requirements.txt -r exporters/requirements.txt

cd pipeline
python -m pipeline.runner --data-dir ../examples/sample-turns --civ "Le Relais" \
  --player Ombrelin --gm-authors Maitre --extraction-version v22.2.2-pastlevel \
  --db ../aurelm.db --no-llm
cd ..
```

This finds three turns and gives them simple summaries. Entities, relations and subjects need a
model.

## Extract with a model

Use a new database file: a turn already processed is not processed again. Replace `--no-llm` in
the command above with one of these:

| Service | Options | Environment |
|---|---|---|
| [Ollama](https://ollama.com), local | `--llm-provider ollama --model qwen3:14b` | after `ollama pull qwen3:14b` |
| [OpenRouter](https://openrouter.ai) | `--llm-provider openrouter --model qwen3:14b` | `OPENROUTER_API_KEY` |
| Any OpenAI-compatible service | `--llm-provider openai_compatible --model <name>` | `AURELM_LLM_BASE_URL`, `AURELM_LLM_API_KEY` |

The prompts were tuned with `qwen3:14b`. A turn takes many model calls: start with one or two.
`pipeline/pipeline_llm_config.example.json` shows how to choose a model per stage
(`--llm-config`).

Turns are Markdown files; `examples/sample-turns` shows the naming that pairs a GM post with the
player's reply. The other accepted layouts are described at the top of
`pipeline/pipeline/loader.py`.

## Run the bot and the chat agent

The agent works with any service that offers the OpenAI Chat Completions API with tool calls.

```bash
export AURELM_LLM_BASE_URL=https://api.openai.com/v1   # or http://localhost:11434/v1 for Ollama
export AURELM_LLM_API_KEY=...                          # not needed by a local service
export AURELM_LLM_MODEL=...                            # the name used by the service
export DISCORD_BOT_TOKEN=...                           # optional
python -m bot --db aurelm.db
```

(In PowerShell: `$env:AURELM_LLM_BASE_URL = "..."`.) The key is sent as `Authorization: Bearer`
and as `x-api-key`. Without a URL and a model the bot still runs and the chat says what is
missing.

Everything else goes in `aurelm_config.json`, next to the database; start from
`aurelm_config.example.json`. Useful keys:

| Key | Use |
|---|---|
| `gm_authors`, `gm_discord_ids` | who the GM is; importing from Discord refuses to run without one |
| `channels` | which Discord channel belongs to which civilization |
| `llm_provider`, `ollama_model` | service and model of the pipeline |
| `llm_base_url`, `model` | same as the variables above |
| `max_tokens_param` | set to `max_completion_tokens` if the service refuses `max_tokens` |
| `default_effort` | `low`, `medium` or `high` for a model that reasons; empty sends nothing |
| `chat_models` | patterns of the models to offer in the chat, for example `["gpt-*"]` |
| `proxy` | HTTP proxy for Discord |

On Discord, the bot needs the *Message Content* intent and the right to read the channels.

## Run the app

Windows with the Flutter SDK (the workflows use 3.44.7) and the Visual Studio C++ tools:

```bash
cd gui
flutter create --platforms=windows .
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d windows
```

The app starts the bot with the `py -3.12` launcher from the repository, so Python 3.12 must be
installed with the packages of `bot/requirements.txt`. The first screens ask for the chat service
(it can be skipped), the database, the Discord bot and the extraction service.

`scripts/build_distribution.ps1` makes a version that runs without Python, and an installer: see
[docs/distribution.md](docs/distribution.md).

## Other tools

```bash
# Wiki: pages in wiki/docs, then a local site (pip install mkdocs-material)
python wiki/generate.py --db aurelm.db --out wiki/docs
mkdocs serve -f wiki/mkdocs.yml

# Exports (they need extracted entities)
python -m exporters graph --db aurelm.db --center "Isaure" --depth 2 --out out/isaure
python -m exporters glossary --db aurelm.db --out out/glossary

# MCP server
cd mcp-server && npm ci && npm run build
AURELM_DB_PATH=../aurelm.db npm start
```

## Tests

```bash
python -m pytest bot/tests
python -m pytest exporters/tests
(cd pipeline && python -m pytest tests)
(cd wiki && python -m pytest tests)
(cd mcp-server && npm ci && npm test)
(cd gui && flutter test)
```

They use no network and no model. Skipped unless you ask for them, because they need something
that is not here: extraction with a running Ollama (`AURELM_LIVE_OLLAMA=1`), the agent's memory
against a real service (`AURELM_LIVE_LLM=1`), a complete generated world (`AURELM_WORLD_DIR`), and
an update server.

Not covered by an automatic test: the quality of what a model extracts or answers, the import from
a real Discord server, and every combination of service and model. The tests in
`gui/integration_test/` need Windows with a display; a workflow runs only `app_boot_test.dart`.

## Known limits

- A model makes mistakes: it misses entities, invents some and merges some wrongly. The app has
  screens to correct them, and corrections are kept.
- Only French turns are supported by the prompts.
- The app is built and used on Windows only. The Python parts and the MCP server also run on
  Linux.
- One GM, one computer: there are no accounts, and players have no access of their own.
- The map generator that produces importable worlds is not part of this repository. The file format
  is described in [docs/world-format.md](docs/world-format.md); maps can also be drawn in the app.
- Activation codes and automatic updates need servers that are not part of this repository. Both
  are off by default.
- Several files are far too long, `bot/tools.py`, `pipeline/pipeline/runner.py` and
  `wiki/generate.py` first.

## Licences

The code is under the [MIT licence](LICENSE).

- Fonts in `gui/assets/fonts`: Cormorant Garamond and Inter, SIL Open Font License 1.1, with their
  licence texts.
- The drawings of the map pack (`bot/map_paint/packs/aurelm-peint`), the map markers
  (`gui/assets/map_icons`) and the application icon were generated by AI for this project.
- Dependencies are installed by their package managers and keep their own licences.
