from fastapi import FastAPI

from .core.config import get_settings
from .features.assistant.router import router as assistant_router
from .features.notifications.router import router as notifications_router

get_settings()  # fail at startup on bad configuration

app = FastAPI(title="TaskMasta API", version="0.1.0")
app.include_router(assistant_router)
app.include_router(notifications_router)


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}
