from pydantic import BaseModel, Field


class DeviceRegistration(BaseModel):
    fid: str = Field(min_length=1, max_length=512)
    platform: str = Field(default="android", max_length=32)


class RegistrationResult(BaseModel):
    registered: bool


class TestNotificationRequest(BaseModel):
    fid: str | None = Field(default=None, max_length=512)
    title: str = Field(default="TaskMasta", max_length=120)
    body: str = Field(default="Push notifications are working.", max_length=500)


class DeliveryResult(BaseModel):
    sent: int
    failed: int
    detail: str = ""
