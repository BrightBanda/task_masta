import logging

import httpx
from pydantic import ValidationError

from ...core.config import Settings
from .schemas import CreateTask, Proposal

log = logging.getLogger(__name__)

# Free gateway models sometimes return the wrong shape.
ATTEMPTS = 3


class AssistantError(Exception):
    """A failure whose message is safe to show to the user."""


def parse_proposal(content: str, known_ids: set[str]) -> Proposal:
    """Validate model output. Raises ValueError when it cannot be trusted."""
    # Some models wrap JSON in a code fence.
    body = content[content.find("{") : content.rfind("}") + 1]
    proposal = Proposal.model_validate_json(body)
    for op in proposal.operations:
        if not isinstance(op, CreateTask) and op.taskId not in known_ids:
            raise ValueError("unknown task id")
    return proposal


async def request_proposal(
    client: httpx.AsyncClient,
    settings: Settings,
    messages: list[dict[str, str]],
    known_ids: set[str] = frozenset(),
) -> Proposal:
    key = settings.kilo_api_key.get_secret_value()
    if not key:
        raise AssistantError("The server has no AI key. Set KILO_API_KEY in backend/.env.")

    for attempt in range(1, ATTEMPTS + 1):
        try:
            response = await client.post(
                f"{settings.ai_base_url}/chat/completions",
                headers={"Authorization": f"Bearer {key}"},
                json={
                    "model": settings.ai_model,
                    "messages": messages,
                    "temperature": 0.2,
                    "response_format": {"type": "json_object"},
                },
            )
        except httpx.HTTPError as error:
            raise AssistantError("The AI service did not respond. Try again.") from error
        if response.status_code == 429:
            raise AssistantError("The AI service is busy. Try again in a minute.")
        if response.is_error:
            log.warning("AI gateway returned %s", response.status_code)
            raise AssistantError(f"The AI service failed ({response.status_code}).")

        try:
            content = response.json()["choices"][0]["message"]["content"]
            return parse_proposal(content, known_ids)
        except (ValueError, ValidationError, KeyError, IndexError, TypeError, AttributeError):
            # Do not log the content: it can hold private task data.
            log.warning("Unusable AI reply (attempt %s of %s)", attempt, ATTEMPTS)

    raise AssistantError("The AI reply was not usable. Try again.")
