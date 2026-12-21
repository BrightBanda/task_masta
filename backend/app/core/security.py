from secrets import compare_digest

from fastapi import Depends, Header, HTTPException

from .config import Settings, get_settings


def require_token(
    authorization: str = Header(default=""),
    settings: Settings = Depends(get_settings),
) -> None:
    token = settings.api_token.get_secret_value()
    if token and not compare_digest(authorization.encode(), f"Bearer {token}".encode()):
        raise HTTPException(401, "Missing or wrong API token.")
