"""Where a request can be sent, in the order it should be tried."""

from dataclasses import dataclass, field
from itertools import count

from ...core.config import Settings

GROQ_URL = "https://api.groq.com/openai/v1"
GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/openai"
CLOUDFLARE_URL = "https://api.cloudflare.com/client/v4/accounts/{account}/ai/v1"

# Spreads requests over the Groq keys instead of always starting with the first.
_turn = count()


@dataclass(frozen=True)
class Target:
    name: str  # safe to log
    url: str
    model: str
    key: str = field(repr=False)
    # Cloudflare's Llama writes worse JSON when forced into JSON mode.
    json_mode: bool = True


def targets(settings: Settings) -> list[Target]:
    keys = [k.strip() for k in settings.groq_api_keys.get_secret_value().split(",") if k.strip()]
    result = [
        Target(f"groq key {i}", GROQ_URL, settings.groq_model, key) for i, key in enumerate(keys, 1)
    ]
    if result:
        start = next(_turn) % len(result)
        result = result[start:] + result[:start]
    gemini = settings.gemini_api_key.get_secret_value()
    if gemini:
        result.append(Target("gemini", GEMINI_URL, settings.gemini_model, gemini))
    cloudflare = cloudflare_target(settings)
    if cloudflare:
        result.append(cloudflare)
    return result


def cloudflare_target(settings: Settings) -> Target | None:
    token = settings.cloudflare_api_token.get_secret_value()
    if not (token and settings.cloudflare_account_id):
        return None
    url = CLOUDFLARE_URL.format(account=settings.cloudflare_account_id)
    return Target("cloudflare", url, settings.cloudflare_model, token, json_mode=False)
