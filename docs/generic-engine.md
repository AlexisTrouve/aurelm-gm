# Generic engine

The extraction and the exporters also work on something else than game turns: a novel, for
instance. Four tables are domain-neutral (`entity_entities`, `entity_aliases`,
`entity_mentions`, `entity_relations`); with `turn_turns` for the chapter numbers, they are all
the exporters read.

## Domain profiles

`pipeline/pipeline/domain_profile.py` lists the entity and relation types a corpus may produce.
Anything else the model returns is dropped.

- `civ` (default): person, place, technology, institution, resource, creature, event,
  civilization, caste, belief.
- `novel`: person, place, creature, event, group, object, belief. Relations are kept only between
  two persons.

The extraction version chooses the profile: `novel-v1` and `novel-v2` use `novel`.

`--exclude-entity-types technology ...` removes types from the profile for one run, for a caller
that fills them by other means. The filter sits at the single point every extraction call goes
through, before anything is stored. It is not retroactive.

## Documents

`--corpus-type documents` reads one Markdown file per chapter. A chapter becomes a turn, numbered
from the file name (`CHAP_T05.md` is 5), so chapters can be added one at a time to the same
database. Stages that need a GM and a player are skipped. Files named `*.zh.md` are ignored.

`--seed names.md` creates the cast first, from a Markdown table of names and their translations:

```
## Personnages

| slug | FR | EN | ZH |
|---|---|---|---|
| ermite | Ermite | Hermit | 隐士人 |
```

A seeded name wins over a nickname found more often in the text, and a mention in one language is
attached to the same person as in another.

```bash
cd pipeline
python -m pipeline.runner --data-dir chapter-01/ --civ "My novel" \
  --corpus-type documents --seed names.md --extraction-version novel-v1 \
  --llm-provider ollama --model qwen3:14b --db ../novel.db
cd ..
python -m exporters characters --db novel.db --out out/characters
```

## Limits

- The prompts are in French. Extraction from Chinese text is weak; the seed only helps to
  recognise names.
- Relations carry no chapter, so the graph cannot be limited to one.
