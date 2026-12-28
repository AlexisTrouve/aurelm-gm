"""The tool summary stored for the agent must not reach the GM's screen."""
import asyncio
import json
from types import SimpleNamespace

from bot.config import BotConfig
from bot.migrations import apply_migrations
from bot.server import BotServer
from bot.sessions import ChatMessage

CALLS = [{"name": "getCivState", "input_summary": "civName='Val'", "result_summary": "Val"}]
STORED = "[getCivState(civName='Val') -> Val]\n\nLe val compte deux cités."


def test_the_list_and_the_conversation_show_the_answer_only(tmp_path):
    db = str(tmp_path / "a.db")
    apply_migrations(db)
    server = BotServer(BotConfig(db_path=db))
    sessions = server._session_manager
    sid = sessions.create_session("Essai", db_path=db).session_id
    sessions.save_message(sid, ChatMessage(role="user", content="[note] Combien ?"))
    sessions.save_message(sid, ChatMessage(role="assistant", content=STORED, tool_calls=CALLS))

    listed = asyncio.run(server._list_sessions(SimpleNamespace(query={})))
    opened = asyncio.run(server._get_session_messages(SimpleNamespace(match_info={"session_id": sid})))

    assert json.loads(listed.text)["sessions"][0]["last_message"] == "Le val compte deux cités."
    assert [m["content"] for m in json.loads(opened.text)["messages"]] == [
        "[note] Combien ?", "Le val compte deux cités."]
    # The agent still gets it.
    assert sessions.load_session(sid).messages[1].content == STORED
