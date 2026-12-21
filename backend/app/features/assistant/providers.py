"""Where a request can be sent, in the order it should be tried."""

from dataclasses import dataclass, field
from itertools import count

from ...core.config import Settings

GROQ_URL = "https://api.groq.com/openai/v1"
GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/openai"
KILO_URL = "https://api.kilo.ai/api/gateway"

# Spreads requests over the Groq keys instead of always starting with the first.
_turn = count()


@dataclass(frozen=True)
class Target:
    name: str  # safe to log
    url: str
    model: str
    key: str = field(repr=False)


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
    kilo = settings.kilo_api_key.get_secret_value()
    if kilo:
        result.append(Target("kilo", KILO_URL, settings.kilo_model, kilo))
    return result


def kilo_target(settings: Settings) -> Target | None:
    """Return the Kilo target if configured, else None."""
    kilo = settings.kilo_api_key.get_secret_value()
    if kilo:
        return Target("kilo", KILO_URL, settings.kilo_model, kilo)
    return None
