# Agent memory

The agent keeps notes for itself, written from what the GM tells it: a correction, a ruling, a
preference. It never stores what the pipeline extracted: extraction makes mistakes, and memory is
where the GM corrects them.

## Tools

- `editMemory(key, content?, description?, type?, civName?, turnNumber?, links?, forget?)`
  creates, updates or forgets. The key plus the civilization identify a memory, so using the same
  key again updates it. Forgetting is reversible; only the GM deletes for good, in the app.
- `discoverMemory(keys?, civName?, type?, includeInactive?)` lists memories without their content,
  or returns the full ones for the given keys.

`links` ties a memory to articles by name: `["entity:Pierre Chantante", "turn:12", "subject:18"]`.
Names that match nothing are skipped. When two entities are merged, links follow the one that
stays (`_redirect_memory_links` in `alias_resolver.py`).

## Recall

Before each answer, `_recall_memories` (`bot/agent.py`) adds memories to the system prompt:

- a `preference` is always added;
- a `fact` is added when the question names its civilization or shares a keyword with it;
- a forgotten memory is never added.

Each one is shown with its key, so the agent can correct it, and with its turn when it has one
("as of turn 12").

A memory wins over the pipeline's data, and the agent must point out the conflict. If data from
later turns disagrees with an anchored memory, it asks whether things changed.

## Storage

`agent_memory` (migration 039) and `agent_memory_links` (040). The screen "Mémoire de l'agent" in
the settings lists, edits, disables and deletes them.

`bot/tests/test_agent_memory.py` covers writing, recall and merging without a model. Whether a
given model uses the tools well depends on the model; `test_agent_memory_live.py` is an opt-in
check against your own service.
