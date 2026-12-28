"""The bot must not outlive the app: an orphan keeps the port and blocks updates."""
import socket
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def healthy(port: int) -> bool:
    try:
        with urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=2) as r:
            return r.status == 200
    except OSError:
        return False


def test_the_bot_stops_when_the_app_closes(tmp_path):
    port = free_port()
    bot = subprocess.Popen(
        [sys.executable, "-m", "bot", "--db", str(tmp_path / "a.db"), "--port", str(port), "--stop-with-parent"],
        cwd=REPO, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    try:
        deadline = time.time() + 40
        while not healthy(port):
            assert bot.poll() is None and time.time() < deadline, "the bot never started"
            time.sleep(0.2)

        bot.stdin.close()  # what the OS does when the app dies

        assert bot.wait(timeout=10) == 0
        assert not healthy(port)
    except subprocess.TimeoutExpired:
        pytest.fail("the bot outlived the app")
    finally:
        bot.kill()
