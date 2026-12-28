import json
import logging
import threading
from dataclasses import dataclass

import httpx
from google.auth.transport.requests import Request
from google.oauth2 import service_account

from ...core.config import Settings

log = logging.getLogger(__name__)

FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
NOTIFICATION_CHANNEL_ID = "taskmasta_notifications"

# Registered device Firebase Installation IDs. Kept in memory like the rest of
# the backend; devices re-register on every app launch.
_lock = threading.Lock()
_fids: set[str] = set()


class NotificationError(Exception):
    """A failure whose message is safe to show to the user."""


@dataclass
class SendResult:
    sent: int
    failed: int
    detail: str = ""


def register_fid(fid: str) -> None:
    with _lock:
        _fids.add(fid)


def unregister_fid(fid: str) -> None:
    with _lock:
        _fids.discard(fid)


def registered_fids() -> list[str]:
    with _lock:
        return sorted(_fids)


def clear_registrations() -> None:
    with _lock:
        _fids.clear()


def _access_token(settings: Settings) -> tuple[str, str]:
    raw = settings.firebase_service_account_json.get_secret_value()
    if not raw.strip():
        raise NotificationError(
            "Push notifications are not set up. Set FIREBASE_SERVICE_ACCOUNT_JSON "
            "on the server."
        )
    try:
        info = json.loads(raw)
        credentials = service_account.Credentials.from_service_account_info(
            info, scopes=[FCM_SCOPE]
        )
        credentials.refresh(Request())
    except Exception as error:  # malformed JSON, bad key, no network
        raise NotificationError("The Firebase service account is not valid.") from error
    project_id = info.get("project_id")
    if not project_id:
        raise NotificationError("The Firebase service account has no project_id.")
    return credentials.token or "", project_id


def _payload(fid: str, title: str, body: str) -> dict:
    return {
        "message": {
            # Firebase Installation IDs are the FCM direct-send target.
            "fid": fid,
            "notification": {"title": title, "body": body},
            "data": {"title": title, "body": body},
            "android": {
                "priority": "high",
                "notification": {
                    "channel_id": NOTIFICATION_CHANNEL_ID,
                    "sound": "default",
                },
            },
        }
    }


async def send_notifications(
    client: httpx.AsyncClient,
    settings: Settings,
    title: str,
    body: str,
    fid: str | None = None,
) -> SendResult:
    targets = [fid] if fid else registered_fids()
    if not targets:
        return SendResult(sent=0, failed=0, detail="No devices are registered yet.")

    token, project_id = _access_token(settings)
    url = f"https://fcm.googleapis.com/v1/projects/{project_id}/messages:send"
    headers = {"Authorization": f"Bearer {token}"}

    sent = 0
    failed = 0
    for target in targets:
        try:
            response = await client.post(
                url, headers=headers, json=_payload(target, title, body)
            )
        except httpx.HTTPError:
            failed += 1
            continue
        if response.status_code == 200:
            sent += 1
            continue
        failed += 1
        # UNREGISTERED (404) means the install is gone.
        if response.status_code == 404:
            unregister_fid(target)
        log.warning("FCM send failed with %s", response.status_code)

    detail = ""
    if sent == 0 and failed:
        detail = "FCM rejected the notification. Check the service account and device registration."
    return SendResult(sent=sent, failed=failed, detail=detail)
