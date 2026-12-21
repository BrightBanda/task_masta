import hashlib
import json
import logging
from time import monotonic

import httpx
from pydantic import ValidationError

from ...core.config import Settings
from .providers import kilo_target, targets
from .schemas import CreateTask, DeleteAllTasks, Proposal

log = logging.getLogger(__name__)

# How many badly shaped replies to accept before giving up.
BAD_REPLIES = 3
# Stop starting new attempts after this long.
DEADLINE_SECONDS = 90
# Cache identical AI requests so repeats cost nothing.
_PROPOSAL_CACHE: dict[str, Proposal] = {}
MAX_CACHE = 200


class AssistantError(Exception):
    """A failure whose message is safe to show to the user."""


def _cache_key(messages: list[dict[str, str]]) -> str:
    payload = json.dumps(messages, sort_keys=True, separators=(",", ":")).encode()
    return hashlib.sha256(payload).hexdigest()


def parse_proposal(content: str, known_ids: set[str]) -> Proposal:
    """Validate model output. Raises ValueError when it cannot be trusted."""
    # Some models wrap JSON in a code fence.
    body = content[content.find("{") : content.rfind("}") + 1]
    proposal = Proposal.model_validate_json(body)
    for op in proposal.operations:
        if not isinstance(op, (CreateTask, DeleteAllTasks)) and op.taskId not in known_ids:
            raise ValueError("unknown task id")
    return proposal


async def request_proposal(
    client: httpx.AsyncClient,
    settings: Settings,
    messages: list[dict[str, str]],
    known_ids: set[str] = frozenset(),
) -> Proposal:
    key = _cache_key(messages)
    cached = _PROPOSAL_CACHE.get(key)
    if cached is not None:
        return cached

    queue = targets(settings)
    if not queue:
        raise AssistantError("The server has no AI key. Set GROQ_API_KEYS in backend/.env.")

    deadline = monotonic() + DEADLINE_SECONDS
    bad_replies = 0
    busy = False
    while queue and bad_replies < BAD_REPLIES and monotonic() < deadline:
        target = queue.pop(0)
        try:
            response = await client.post(
                f"{target.url}/chat/completions",
                headers={"Authorization": f"Bearer {target.key}"},
                json={
                    "model": target.model,
                    "messages": messages,
                    "temperature": 0.2,
                    "response_format": {"type": "json_object"},
                },
            )
        except httpx.HTTPError as error:
            log.warning("%s did not respond (%s)", target.name, type(error).__name__)
            continue
        if response.is_error:
            busy = busy or response.status_code == 429
            log.warning("%s returned %s", target.name, response.status_code)
            continue

        try:
            content = response.json()["choices"][0]["message"]["content"]
            proposal = parse_proposal(content, known_ids)
            if len(_PROPOSAL_CACHE) < MAX_CACHE:
                _PROPOSAL_CACHE[key] = proposal
            return proposal
        except (ValueError, ValidationError, KeyError, IndexError, TypeError, AttributeError):
            # Do not log the content: it can hold private task data.
            bad_replies += 1
            log.warning("Unusable reply from %s", target.name)
            queue.append(target)  # try it again after the others

    if bad_replies:
        raise AssistantError("The AI reply was not usable. Try again.")
    if busy:
        raise AssistantError("The AI service is busy. Try again in a minute.")
    raise AssistantError("The AI service is unavailable. Try again.")


async def request_kilo_proposal(
    client: httpx.AsyncClient,
    settings: Settings,
    messages: list[dict[str, str]],
    known_ids: set[str] = frozenset(),
) -> Proposal:
    """Send to the Kilo model only (free tier, slower, for background jobs)."""
    target = kilo_target(settings)
    if not target:
        raise AssistantError(
            "Kilo API key not configured. Set KILO_API_KEY in backend/.env."
        )

    deadline = monotonic() + DEADLINE_SECONDS
    bad_replies = 0
    while bad_replies < BAD_REPLIES and monotonic() < deadline:
        try:
            response = await client.post(
                f"{target.url}/chat/completions",
                headers={"Authorization": f"Bearer {target.key}"},
                json={
                    "model": target.model,
                    "messages": messages,
                    "temperature": 0.2,
                    "response_format": {"type": "json_object"},
                },
                timeout=60.0,
            )
        except httpx.HTTPError as error:
            log.warning("Kilo did not respond (%s)", type(error).__name__)
            bad_replies += 1
            continue
        if response.is_error:
            log.warning("Kilo returned %s", response.status_code)
            bad_replies += 1
            continue

        try:
            content = response.json()["choices"][0]["message"]["content"]
            return parse_proposal(content, known_ids)
        except (ValueError, ValidationError, KeyError, IndexError, TypeError, AttributeError):
            # Do not log the content: it can hold private task data.
            bad_replies += 1
            log.warning("Unusable reply from kilo")

    raise AssistantError("The background AI processing failed. Try again.")
