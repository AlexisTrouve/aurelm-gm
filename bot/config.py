"""Configuration loader for Aurelm bot.

Reads aurelm_config.json (next to DB) and secrets from env vars.
"""

from __future__ import annotations

import json
import os
from dataclasses import dataclass, field
from pathlib import Path


@dataclass
class ChannelConfig:
    channel_id: str
    civ_name: str
    player: str


@dataclass
class BotConfig:
    db_path: str
    bot_port: int = 8473
    proxy: str | None = None
    wiki_dir: str | None = None
    # Display-name prefixes of GM accounts. Empty by default: every game has its own GM,
    # set per install (wizard / settings / aurelm_config.json). Empty = keep the
    # pipeline's own detection (callers only override GM_AUTHORS when non-empty).
    gm_authors: list[str] = field(default_factory=list)
    # Discord user IDs of GM accounts (immutable, preferred over display names)
    gm_discord_ids: list[str] = field(default_factory=list)
    channels: list[ChannelConfig] = field(default_factory=list)
    # llm_provider / ollama_model drive the PIPELINE (turn ingestion), not the chat agent.
    llm_provider: str = "ollama"  # pipeline: 'ollama' | 'openrouter' | 'openai_compatible'
    ollama_model: str = "qwen3:14b"  # pipeline extraction model, whatever the provider
    extraction_version: str = "v22.2.2-pastlevel"
    discord_token: str = ""

    # --- Chat agent: any OpenAI-compatible service -----------------------------
    # WHAT: base URL + key + model of a service speaking OpenAI Chat Completions with
    # tool calls (OpenAI, OpenRouter, a self-hosted gateway, Ollama's /v1 endpoint...).
    # WHY empty: no service is assumed. Without a URL and a model the bot runs, the
    # chat answers 503 with a message naming the settings to fill in.
    llm_base_url: str = ""              # e.g. https://api.openai.com/v1
    llm_api_key: str = ""               # optional: a local service often needs none
    model: str = ""                     # default chat model id, as the service names it
    # Model ids offered by the chat picker, as shell patterns ("gpt-*"). Empty = every
    # model the service lists.
    chat_models: list[str] = field(default_factory=list)
    # `reasoning_effort` sent with each request: low | medium | high | xhigh | max.
    # Empty = the field is not sent and the app hides the picker, because a service may
    # reject it for a model that does not reason.
    default_effort: str = ""
    # Name of the field that bounds the answer length. OpenAI's reasoning models want
    # "max_completion_tokens"; most other services only know "max_tokens".
    max_tokens_param: str = "max_tokens"
    request_timeout: float = 300.0      # a long tool-using turn is slow, not stuck
    llm_max_retries: int = 2            # SDK retries on 429 / 5xx / connection errors
    # Model that writes the chat-session compaction summary. Summarizing is mechanical:
    # a small model does it for less. Empty = the chat model.
    compaction_model: str = ""

    @property
    def has_discord(self) -> bool:
        return bool(self.discord_token)

    @property
    def has_llm(self) -> bool:
        """True when the chat agent has a service to call (a URL and a model)."""
        return bool(self.llm_base_url and self.model)

    @property
    def pipeline_llm_key(self) -> str | None:
        """API key for the PIPELINE's LLM provider, or None when it needs none from us.

        `openai_compatible` shares the chat agent's service, hence its key. Ollama is
        local; OpenRouter is another service and the provider reads its own key.
        """
        return self.llm_api_key or None if self.llm_provider == "openai_compatible" else None

    @property
    def pipeline_llm_base_url(self) -> str | None:
        """Service URL for the pipeline, or None for the provider's own default."""
        return self.llm_base_url or None if self.llm_provider == "openai_compatible" else None


# Shown by the log, by /chat and on Discord when the agent has no service to call.
LLM_SETUP_HINT = (
    "Agent non configuré : renseignez l'URL et le modèle d'un service compatible OpenAI "
    "(AURELM_LLM_BASE_URL et AURELM_LLM_MODEL, ou llm_base_url et model dans "
    "aurelm_config.json), et sa clé dans AURELM_LLM_API_KEY s'il en demande une."
)


def load_config(db_path: str, port_override: int | None = None) -> BotConfig:
    """Load config from aurelm_config.json next to the DB file, plus env vars."""
    db_dir = Path(db_path).parent
    config_file = db_dir / "aurelm_config.json"

    cfg = BotConfig(db_path=db_path)
    data: dict = {}

    if config_file.exists():
        with open(config_file, "r", encoding="utf-8") as f:
            data = json.load(f)

        cfg.bot_port = data.get("bot_port", cfg.bot_port)
        cfg.proxy = data.get("proxy")
        cfg.wiki_dir = data.get("wiki_dir")
        cfg.gm_authors = data.get("gm_authors", cfg.gm_authors)
        cfg.llm_provider = data.get("llm_provider", cfg.llm_provider)
        cfg.ollama_model = data.get("ollama_model", cfg.ollama_model)
        cfg.extraction_version = data.get("extraction_version", cfg.extraction_version)
        cfg.gm_discord_ids = data.get("gm_discord_ids", cfg.gm_discord_ids)
        # Chat agent service
        cfg.llm_base_url = data.get("llm_base_url", cfg.llm_base_url)
        cfg.chat_models = data.get("chat_models", cfg.chat_models)
        cfg.max_tokens_param = data.get("max_tokens_param", cfg.max_tokens_param)
        cfg.llm_max_retries = data.get("llm_max_retries", cfg.llm_max_retries)
        cfg.model = data.get("model", cfg.model)
        cfg.default_effort = data.get("default_effort", cfg.default_effort)
        cfg.request_timeout = data.get("request_timeout", cfg.request_timeout)
        cfg.compaction_model = data.get("compaction_model", cfg.compaction_model)

        for ch_id, ch_data in data.get("channels", {}).items():
            cfg.channels.append(ChannelConfig(
                channel_id=ch_id,
                civ_name=ch_data["civ_name"],
                player=ch_data.get("player", ""),
            ))

    if port_override is not None:
        cfg.bot_port = port_override

    # Secrets and the chat service: env vars take priority over aurelm_config.json values
    cfg.discord_token = (
        os.environ.get("DISCORD_BOT_TOKEN")
        or data.get("discord_token", "")
    )
    # The desktop app hands these three over through the environment.
    cfg.llm_api_key = os.environ.get("AURELM_LLM_API_KEY") or data.get("llm_api_key", "")
    cfg.llm_base_url = os.environ.get("AURELM_LLM_BASE_URL") or cfg.llm_base_url
    cfg.model = os.environ.get("AURELM_LLM_MODEL") or cfg.model

    return cfg
