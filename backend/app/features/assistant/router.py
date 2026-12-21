from collections.abc import AsyncIterator

import httpx
from fastapi import APIRouter, Depends, HTTPException

from ...core.config import Settings, get_settings
from ...core.security import require_token
from .prompts import chat_messages, interpret_messages
from .schemas import ChatRequest, CreateTask, InterpretRequest, Proposal
from .service import AssistantError, request_proposal

router = APIRouter(
    prefix="/api/v1/assistant",
    tags=["assistant"],
    dependencies=[Depends(require_token)],
)


async def get_client() -> AsyncIterator[httpx.AsyncClient]:
    async with httpx.AsyncClient(timeout=30) as client:
        yield client


@router.post("/interpret", response_model_exclude_none=True)
async def interpret(
    request: InterpretRequest,
    client: httpx.AsyncClient = Depends(get_client),
    settings: Settings = Depends(get_settings),
) -> Proposal:
    try:
        proposal = await request_proposal(client, settings, interpret_messages(request))
    except AssistantError as error:
        raise HTTPException(502, str(error)) from error
    # A note can only ever create tasks.
    proposal.operations = [o for o in proposal.operations if isinstance(o, CreateTask)]
    return proposal


@router.post("/chat", response_model_exclude_none=True)
async def chat(
    request: ChatRequest,
    client: httpx.AsyncClient = Depends(get_client),
    settings: Settings = Depends(get_settings),
) -> Proposal:
    try:
        return await request_proposal(
            client, settings, chat_messages(request), {t.id for t in request.tasks}
        )
    except AssistantError as error:
        raise HTTPException(502, str(error)) from error


@router.post("/background", response_model_exclude_none=True)
async def background(
    request: ChatRequest,
    client: httpx.AsyncClient = Depends(get_client),
    settings: Settings = Depends(get_settings),
) -> Proposal:
    """Process a large prompt with the Cloudflare worker, away from the main providers."""
    try:
        return await request_proposal(
            client,
            settings,
            chat_messages(request),
            {t.id for t in request.tasks},
            background=True,
        )
    except AssistantError as error:
        raise HTTPException(502, str(error)) from error
