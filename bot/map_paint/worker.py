"""Paint the background of ONE map, in a process of its own.

WHY a process: a painting takes half a minute of processor and about 1 GB. Here it can
neither slow the chat down nor take the bot with it, and its memory goes back at the end.

    python -m bot.map_paint.worker --db game.aurelm.db --map-id 1
"""
from __future__ import annotations

import argparse
import os
from contextlib import closing

from ..parent_watch import stop_with_parent
from . import store
from .cells import lay_out
from .facts import active_pack, pack_digest, read_facts
from .pack import AssetPack
from .painter import paint


def paint_map(db_path: str, map_id: int) -> str:
    """Paint and publish; returns the fingerprint of what was painted."""
    with closing(store.connect(db_path)) as conn:
        facts = read_facts(conn, map_id)
    folder = active_pack()
    fingerprint = facts.fingerprint(pack_digest(folder))
    store.publish(db_path, map_id, fingerprint, paint(lay_out(facts), AssetPack(folder)))
    return fingerprint


def main(argv: list[str] | None = None) -> None:
    ap = argparse.ArgumentParser(prog="python -m bot.map_paint.worker")
    ap.add_argument("--db", required=True)
    ap.add_argument("--map-id", type=int, required=True)
    ap.add_argument("--stop-with-parent", action="store_true",
                    help="Exit when stdin closes, i.e. when the bot ends.")
    args = ap.parse_args(argv)
    if args.stop_with_parent:
        stop_with_parent()
    if hasattr(os, "nice"):  # on Windows, the bot sets the priority when it starts us
        os.nice(10)
    paint_map(args.db, args.map_id)


if __name__ == "__main__":
    main()
