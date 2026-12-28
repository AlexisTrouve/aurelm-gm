# Pipeline scripts

Run by hand; the pipeline itself never calls them. Install `pipeline/requirements.txt` first.

## benchmark.py

Runs the entity extraction on one or more turns and scores it against a reference file
that you write (precision, recall, F1). No reference data is distributed here. The file
format and an example command are in the script's docstring.

```bash
cd pipeline
python scripts/benchmark.py --help
```

It uses a temporary database and calls the LLM provider you choose.

## backfill_civ_relations.py

Fills the relations between civilizations on an existing database: detects which civilization
mentions which, then asks the LLM for an opinion per pair. Safe to run again. `--no-llm` stops
after the detection.

```bash
python pipeline/scripts/backfill_civ_relations.py --db aurelm.db --no-llm
```
