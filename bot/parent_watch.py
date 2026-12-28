"""Stop the bot when the app that spawned it goes away.

WHY: Windows does not kill children with their parent. Closing the app window left
python.exe running: it held port 8473 (the next app version would have talked to the
OLD bot) and locked the install directory (the installer then gave up).

HOW: the app keeps the write end of our stdin open and never writes to it. However the
app ends — closed, crashed, killed — the OS closes that pipe and our read returns.
"""

from __future__ import annotations

import os
import sys
import threading


def stop_with_parent() -> None:
    """Exit this process as soon as stdin reaches end of file."""

    def wait() -> None:
        # Not sys.stdin: its lock, held by this waiting thread, crashes a process that
        # ends by itself (the map painter).
        while os.read(sys.stdin.fileno(), 1):
            pass
        # os._exit, not sys.exit: this is not the main thread, and a sync running in a
        # worker thread would keep the interpreter alive. SQLite rolls an open
        # transaction back at the next opening.
        os._exit(0)

    threading.Thread(target=wait, name="parent-watch", daemon=True).start()
