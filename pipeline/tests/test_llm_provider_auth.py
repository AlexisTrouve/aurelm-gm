"""Wiring of the remote LLM providers: auth headers, URL, request body."""

from __future__ import annotations

import pytest

from pipeline.llm_provider import OpenRouterProvider, create_provider

URL = "http://llm.example/v1"


@pytest.fixture(autouse=True)
def _no_ambient_service(monkeypatch):
    """A developer's own variables must not decide what these tests see."""
    for var in ("AURELM_LLM_BASE_URL", "AURELM_LLM_API_KEY", "OPENROUTER_API_KEY"):
        monkeypatch.delenv(var, raising=False)


def test_openai_compatible_sends_both_auth_headers():
    """Bearer is the standard; x-api-key is what some gateways read instead."""
    provider = create_provider("openai_compatible", api_key="test_key", base_url=URL)
    headers = provider._get_client().headers
    assert headers["Authorization"] == "Bearer test_key"
    assert headers["x-api-key"] == "test_key"
    assert provider.base_url == URL


def test_openai_compatible_requires_a_url():
    """No URL → an error naming the setting, not a call to a default service."""
    with pytest.raises(ValueError, match="AURELM_LLM_BASE_URL"):
        create_provider("openai_compatible", api_key="test_key")


def test_openai_compatible_never_borrows_the_openrouter_key(monkeypatch):
    """A local service without a key must not receive another service's secret."""
    monkeypatch.setenv("OPENROUTER_API_KEY", "sk-or-secret")
    provider = create_provider("openai_compatible", base_url=URL)
    headers = provider._get_client().headers
    assert "sk-or-secret" not in str(dict(headers))
    assert "x-api-key" not in headers


@pytest.mark.parametrize("name, model_sent, has_vendor_fields", [
    ("openai_compatible", "llama3.1:8b", False),
    ("openrouter", "meta-llama/llama-3.1-8b-instruct", True),
])
def test_request_body_per_provider(monkeypatch, name, model_sent, has_vendor_fields):
    """OpenRouter's model ids and extra fields stay out of a generic service's request."""
    provider = create_provider(name, api_key="k", base_url=URL)
    sent = {}

    def fake_post(body):
        sent.update(body)
        return {"choices": [{"message": {"content": "ok"}}]}

    monkeypatch.setattr(provider, "_post_with_retry", fake_post)
    assert provider.chat("llama3.1:8b", [{"role": "user", "content": "hi"}]) == "ok"
    assert sent["model"] == model_sent
    assert ("provider" in sent and "reasoning" in sent) is has_vendor_fields


def test_openrouter_sends_no_x_api_key():
    """OpenRouter needs only the standard header."""
    provider = OpenRouterProvider(api_key="sk-or-test")
    client = provider._get_client()
    assert "x-api-key" not in client.headers
    assert "Bearer sk-or-test" in client.headers.get("Authorization", "")
