import httpx
import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings, get_settings
from app.features.assistant.router import get_client
from app.main import app


def reply(content: str) -> httpx.Response:
    return httpx.Response(200, json={"choices": [{"message": {"content": content}}]})


@pytest.fixture
def api():
    """Returns a factory: give it the gateway's replies, get a test client."""

    def make(*replies, token=""):
        queue = list(replies)
        transport = httpx.MockTransport(lambda request: queue.pop(0))
        app.dependency_overrides[get_client] = lambda: httpx.AsyncClient(transport=transport)
        app.dependency_overrides[get_settings] = lambda: Settings(
            _env_file=None, kilo_api_key="test", api_token=token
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
        '{"type":"delete_task","taskId":"1"}',
    ],
)
def test_rejects_unsafe_operations(api, operation):
    bad = reply(f'{{"operations":[{operation}]}}')
    client = api(bad, bad, bad)
    body = {"message": "hi", "today": "2026-12-21", "tasks": []}
    assert client.post("/api/v1/assistant/chat", json=body).status_code == 502


def test_gateway_error_is_readable(api):
    response = api(httpx.Response(500)).post("/api/v1/assistant/interpret", json=NOTE)
    assert response.status_code == 502
    assert "500" in response.json()["detail"]


def test_token_is_enforced_when_configured(api):
    client = api(reply(CREATE), token="secret")
    assert client.post("/api/v1/assistant/interpret", json=NOTE).status_code == 401
    ok = client.post(
        "/api/v1/assistant/interpret", json=NOTE, headers={"Authorization": "Bearer secret"}
    )
    assert ok.status_code == 200


def test_paid_models_are_refused():
    with pytest.raises(ValueError):
        Settings(_env_file=None, ai_model="openai/gpt-4o-mini")
