"""Tests for bot.config."""

from __future__ import annotations

import json
from pathlib import Path

from bot.config import BotConfig, load_config


class TestLoadConfig:
    def test_defaults(self, tmp_path, monkeypatch):
        db_path = str(tmp_path / "aurelm.db")
        Path(db_path).touch()

        for var in ("DISCORD_BOT_TOKEN", "AURELM_LLM_BASE_URL", "AURELM_LLM_API_KEY", "AURELM_LLM_MODEL"):
            monkeypatch.delenv(var, raising=False)
        cfg = load_config(db_path)
        assert cfg.db_path == db_path
        assert cfg.bot_port == 8473
        assert cfg.proxy is None
        assert not cfg.has_discord
        assert not cfg.has_llm

    def test_loads_json(self, tmp_path):
        db_path = str(tmp_path / "aurelm.db")
        Path(db_path).touch()

        config_data = {
            "bot_port": 9999,
            "proxy": "http://proxy.example:8080",
            "wiki_dir": "wiki",
            "gm_authors": ["Maitre"],
            "channels": {
                "12345": {"civ_name": "Test Civ", "player": "TestPlayer"}
            },
        }
        config_file = tmp_path / "aurelm_config.json"
        config_file.write_text(json.dumps(config_data))

        cfg = load_config(db_path)
        assert cfg.bot_port == 9999
        assert cfg.proxy == "http://proxy.example:8080"
        assert cfg.gm_authors == ["Maitre"]
        assert len(cfg.channels) == 1
        assert cfg.channels[0].channel_id == "12345"
        assert cfg.channels[0].civ_name == "Test Civ"

    def test_port_override(self, tmp_path):
        db_path = str(tmp_path / "aurelm.db")
        Path(db_path).touch()

        cfg = load_config(db_path, port_override=5555)
        assert cfg.bot_port == 5555

    def test_env_vars(self, tmp_path, monkeypatch):
        db_path = str(tmp_path / "aurelm.db")
        Path(db_path).touch()

        monkeypatch.setenv("DISCORD_BOT_TOKEN", "test-token")
        monkeypatch.setenv("AURELM_LLM_BASE_URL", "http://llm.example/v1")
        monkeypatch.setenv("AURELM_LLM_API_KEY", "llm-key")
        monkeypatch.setenv("AURELM_LLM_MODEL", "from-env")
        (tmp_path / "aurelm_config.json").write_text(json.dumps({"model": "from-file"}))

        cfg = load_config(db_path)
        assert cfg.has_discord
        assert cfg.has_llm
        assert cfg.discord_token == "test-token"
        assert cfg.llm_api_key == "llm-key"
        assert cfg.model == "from-env"

    def test_llm_needs_a_url_and_a_model_but_no_key(self):
        """A local service has no key; without a URL or a model nothing can answer."""
        assert BotConfig(db_path="x", llm_base_url="http://localhost/v1", model="m").has_llm
        assert not BotConfig(db_path="x", llm_base_url="http://localhost/v1").has_llm
        assert not BotConfig(db_path="x", model="m", llm_api_key="k").has_llm


class TestPipelineLlm:
    """The PIPELINE's LLM service (ingestion), shared with the chat agent only when
    the provider is the same generic service."""

    def _cfg(self, provider):
        return BotConfig(db_path=None, llm_provider=provider,
                         llm_api_key="agent-key", llm_base_url="http://llm.example/v1")

    def test_openai_compatible_shares_the_agent_service(self):
        cfg = self._cfg("openai_compatible")
        assert cfg.pipeline_llm_key == "agent-key"
        assert cfg.pipeline_llm_base_url == "http://llm.example/v1"

    def test_other_providers_never_receive_the_agent_key(self):
        """Ollama needs none; OpenRouter is another service with its own key."""
        for provider in ("ollama", "openrouter"):
            cfg = self._cfg(provider)
            assert cfg.pipeline_llm_key is None
            assert cfg.pipeline_llm_base_url is None
