import json

import httpx
import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings, get_settings
from app.features.notifications.router import get_client
from app.features.notifications.service import clear_registrations, registered_fids
from app.main import app


@pytest.fixture(autouse=True)
def fresh_registrations():
    clear_registrations()
    yield
    clear_registrations()


@pytest.fixture
def make_client():
    def make(*, settings: Settings | None = None, transport=None):
        if transport is not None:
            app.dependency_overrides[get_client] = lambda: httpx.AsyncClient(
                transport=transport
            )
        app.dependency_overrides[get_settings] = lambda: settings or Settings(
            _env_file=None
        )
        return TestClient(app)

    yield make
    app.dependency_overrides.clear()


def test_register_and_unregister_fid(make_client):
    client = make_client()
    response = client.post(
        "/api/v1/notifications/register", json={"fid": "fid-1", "platform": "android"}
    )
    assert response.status_code == 200
    assert response.json() == {"registered": True}
    assert registered_fids() == ["fid-1"]

    response = client.post("/api/v1/notifications/unregister", json={"fid": "fid-1"})
    assert response.status_code == 200
    assert response.json() == {"registered": False}
    assert registered_fids() == []


def test_test_notification_without_devices(make_client):
    client = make_client()
    response = client.post("/api/v1/notifications/test", json={})
    assert response.status_code == 200
    assert response.json() == {
        "sent": 0,
        "failed": 0,
        "detail": "No devices are registered yet.",
    }


def test_sends_notification_to_registered_fids(make_client, monkeypatch):
    sent_requests = []

    def handler(request: httpx.Request) -> httpx.Response:
        sent_requests.append(request)
        return httpx.Response(200, json={"name": "projects/p/messages/1"})

    monkeypatch.setattr(
        "app.features.notifications.service._access_token",
        lambda settings: ("access-token", "taskmasta-95c68"),
    )
    client = make_client(transport=httpx.MockTransport(handler))
    client.post("/api/v1/notifications/register", json={"fid": "fid-1"})
    client.post("/api/v1/notifications/register", json={"fid": "fid-2"})

    response = client.post(
        "/api/v1/notifications/test", json={"title": "Hello", "body": "World"}
    )
    assert response.status_code == 200
    assert response.json() == {"sent": 2, "failed": 0, "detail": ""}
    assert len(sent_requests) == 2
    assert str(sent_requests[0].url) == (
        "https://fcm.googleapis.com/v1/projects/taskmasta-95c68/messages:send"
    )
    assert sent_requests[0].headers["authorization"] == "Bearer access-token"
    body = json.loads(sent_requests[0].content)
    assert body["message"]["fid"] == "fid-1"
    assert body["message"]["notification"] == {"title": "Hello", "body": "World"}
    assert (
        body["message"]["android"]["notification"]["channel_id"]
        == "taskmasta_notifications"
    )


def test_unregistered_fid_is_dropped(make_client, monkeypatch):
    monkeypatch.setattr(
        "app.features.notifications.service._access_token",
        lambda settings: ("access-token", "taskmasta-95c68"),
    )
    client = make_client(
        transport=httpx.MockTransport(
            lambda request: httpx.Response(404, json={"error": {"status": "NOT_FOUND"}})
        )
    )
    client.post("/api/v1/notifications/register", json={"fid": "gone"})

    response = client.post(
        "/api/v1/notifications/test",
        json={"fid": "gone", "title": "Hi", "body": "There"},
    )
    assert response.status_code == 502
    assert registered_fids() == []


def test_missing_service_account_is_explained(make_client):
    client = make_client()
    client.post("/api/v1/notifications/register", json={"fid": "fid-1"})
    response = client.post("/api/v1/notifications/test", json={})
    assert response.status_code == 502
    assert "FIREBASE_SERVICE_ACCOUNT_JSON" in response.json()["detail"]


def test_token_is_enforced(make_client):
    client = make_client(settings=Settings(_env_file=None, api_token="secret"))
    response = client.post("/api/v1/notifications/register", json={"fid": "fid-1"})
    assert response.status_code == 401
