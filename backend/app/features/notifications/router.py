from collections.abc import AsyncIterator

import httpx
from fastapi import APIRouter, Depends, HTTPException

from ...core.config import Settings, get_settings
from ...core.security import require_token
from .schemas import (
    DeliveryResult,
    DeviceRegistration,
    RegistrationResult,
    TestNotificationRequest,
)
from .service import (
    NotificationError,
    register_fid,
    send_notifications,
    unregister_fid,
)

router = APIRouter(
    prefix="/api/v1/notifications",
    tags=["notifications"],
    dependencies=[Depends(require_token)],
)


async def get_client() -> AsyncIterator[httpx.AsyncClient]:
    async with httpx.AsyncClient(timeout=30) as client:
        yield client


@router.post("/register", response_model=RegistrationResult)
def register(request: DeviceRegistration) -> RegistrationResult:
    register_fid(request.fid)
    return RegistrationResult(registered=True)


@router.post("/unregister", response_model=RegistrationResult)
def unregister(request: DeviceRegistration) -> RegistrationResult:
    unregister_fid(request.fid)
    return RegistrationResult(registered=False)


@router.post("/test", response_model=DeliveryResult)
async def test_notification(
    request: TestNotificationRequest,
    client: httpx.AsyncClient = Depends(get_client),
    settings: Settings = Depends(get_settings),
) -> DeliveryResult:
    try:
        result = await send_notifications(
            client, settings, request.title, request.body, request.fid
        )
    except NotificationError as error:
        raise HTTPException(502, str(error)) from error
    if result.sent == 0 and result.failed:
        raise HTTPException(502, result.detail or "Could not send the notification.")
    return DeliveryResult(
        sent=result.sent, failed=result.failed, detail=result.detail
    )
