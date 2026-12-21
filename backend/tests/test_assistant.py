import httpx
import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings, get_settings
from app.features.assistant.router import get_client
from app.features.assistant.service import _PROPOSAL_CACHE
from app.main import app


def reply(content: str) -> httpx.Response:
    return httpx.Response(200, json={"choices": [{"message": {"content": content}}]})


@pytest.fixture(autouse=True)
def fresh_cache():
    """Identical requests are cached; keep tests from sharing answers."""
    _PROPOSAL_CACHE.clear()


@pytest.fixture
def api():
    """Returns a factory: give it the gateway's replies, get a test client."""

    def make(*replies, token=""):
        queue = list(replies)
        transport = httpx.MockTransport(lambda request: queue.pop(0))
        app.dependency_overrides[get_client] = lambda: httpx.AsyncClient(transport=transport)
        app.dependency_overrides[get_settings] = lambda: Settings(
            _env_file=None, groq_api_keys="test", gemini_api_key="", api_token=token
        )
        return TestClient(app)

    yield make
    app.dependency_overrides.clear()


NOTE = {"text": "buy milk", "today": "2026-12-21"}
CREATE = '{"message":"ok","operations":[{"type":"create_task","task":{"title":"Buy milk","dueDate":""}}]}'


def test_interpret_returns_validated_tasks(api):
    response = api(reply(f"```json\n{CREATE}\n```")).post("/api/v1/assistant/interpret", json=NOTE)
    assert response.status_code == 200
    assert response.json()["operations"] == [{"type": "create_task", "task": {"title": "Buy milk"}}]


def test_retries_a_malformed_reply(api):
    client = api(reply('{"message":"oops"}'), reply(CREATE))
    assert client.post("/api/v1/assistant/interpret", json=NOTE).status_code == 200


@pytest.mark.parametrize(
    "operation",
    [
        '{"type":"complete_task","taskId":"invented"}',
        '{"type":"create_task","task":{"title":"x","priority":"urgent"}}',
        '{"type":"create_task","task":{"title":"x","dueDate":"2026-02-30"}}',
        '{"type":"delete_task","taskId":"invented"}',
        '{"type":"drop_tasks"}',
    ],
)
def test_rejects_unsafe_operations(api, operation):
    bad = reply(f'{{"operations":[{operation}]}}')
    client = api(bad, bad, bad)
    body = {"message": "hi", "today": "2026-12-21", "tasks": []}
    assert client.post("/api/v1/assistant/chat", json=body).status_code == 502


def test_gateway_error_is_readable(api):
    response = api(httpx.Response(429)).post("/api/v1/assistant/interpret", json=NOTE)
    assert response.status_code == 502
    assert "busy" in response.json()["detail"]


def test_token_is_enforced_when_configured(api):
    client = api(reply(CREATE), token="secret")
    assert client.post("/api/v1/assistant/interpret", json=NOTE).status_code == 401
    ok = client.post(
        "/api/v1/assistant/interpret", json=NOTE, headers={"Authorization": "Bearer secret"}
    )
    assert ok.status_code == 200


def test_unapproved_models_are_refused():
    with pytest.raises(ValueError):
        Settings(_env_file=None, groq_model="something-paid")


@pytest.mark.parametrize("status", [401, 429, 503])
def test_tries_groq_keys_then_gemini_then_cloudflare(status):
    seen = []

    def handle(request):
        seen.append((request.url.host, request.headers["authorization"]))
        return reply(CREATE) if len(seen) == 4 else httpx.Response(status)

    settings = Settings(
        _env_file=None,
        groq_api_keys="one, two",
        gemini_api_key="g",
        cloudflare_api_token="c",
        cloudflare_account_id="acct",
        api_token="",
    )
    app.dependency_overrides[get_client] = lambda: httpx.AsyncClient(
        transport=httpx.MockTransport(handle)
    )
    app.dependency_overrides[get_settings] = lambda: settings
    try:
        assert TestClient(app).post("/api/v1/assistant/interpret", json=NOTE).status_code == 200
    finally:
        app.dependency_overrides.clear()
    assert {key for _, key in seen[:2]} == {"Bearer one", "Bearer two"}
    assert seen[2:] == [
        ("generativelanguage.googleapis.com", "Bearer g"),
        ("api.cloudflare.com", "Bearer c"),
    ]


def test_chat_can_propose_deletions(api):
    ops = '{"operations":[{"type":"delete_task","taskId":"t1"},{"type":"delete_all_tasks"}]}'
    task = {"id": "t1", "title": "x", "status": "pending", "priority": "normal"}
    body = {"message": "delete", "today": "2026-12-21", "tasks": [task]}
    response = api(reply(ops)).post("/api/v1/assistant/chat", json=body)
    assert [o["type"] for o in response.json()["operations"]] == ["delete_task", "delete_all_tasks"]


def test_a_note_cannot_delete(api):
    ops = '{"operations":[{"type":"delete_all_tasks"}]}'
    response = api(reply(ops)).post("/api/v1/assistant/interpret", json=NOTE)
    assert response.json()["operations"] == []


def test_background_uses_only_cloudflare():
    seen = []

    def handle(request):
        seen.append((request.url.host, request.url.path))
        return reply(CREATE)

    settings = Settings(
        _env_file=None,
        groq_api_keys="one",
        gemini_api_key="g",
        cloudflare_api_token="c",
        cloudflare_account_id="acct",
        api_token="",
    )
    app.dependency_overrides[get_client] = lambda: httpx.AsyncClient(
        transport=httpx.MockTransport(handle)
    )
    app.dependency_overrides[get_settings] = lambda: settings
    try:
        body = {"message": "background note", "today": "2026-12-21"}
        assert TestClient(app).post("/api/v1/assistant/background", json=body).status_code == 200
    finally:
        app.dependency_overrides.clear()
    assert seen == [("api.cloudflare.com", "/client/v4/accounts/acct/ai/v1/chat/completions")]


def test_background_needs_cloudflare(api):
    body = {"message": "x", "today": "2026-12-21"}
    assert api().post("/api/v1/assistant/background", json=body).status_code == 502
