from functools import lru_cache
from pathlib import Path

from pydantic import SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# Models that passed the latency and accuracy benchmark on a free tier.
GROQ_MODELS = {"openai/gpt-oss-120b", "openai/gpt-oss-20b", "qwen/qwen3.8-27b"}
GEMINI_MODELS = {"gemini-3.5-flash-lite", "gemini-3.1-flash-lite"}
CLOUDFLARE_MODELS = {"@cf/meta/llama-3.3-70b-instruct-fp8-fast"}


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=Path(__file__).resolve().parents[2] / ".env", extra="ignore"
    )

    # One key, or several separated by commas.
    groq_api_keys: SecretStr = SecretStr("")
    groq_model: str = "openai/gpt-oss-120b"
    gemini_api_key: SecretStr = SecretStr("")
    gemini_model: str = "gemini-3.5-flash-lite"
    # Cloudflare Workers AI: last resort, and the only provider for background jobs.
    # The free plan covers 10,000 neurons a day (about 270 notes).
    cloudflare_api_token: SecretStr = SecretStr("")
    cloudflare_account_id: str = ""
    cloudflare_model: str = "@cf/meta/llama-3.3-70b-instruct-fp8-fast"
    # When set, clients must send it as a bearer token.
    api_token: SecretStr = SecretStr("")
    # Firebase service-account JSON (one line) for sending FCM notifications.
    firebase_service_account_json: SecretStr = SecretStr("")

    @field_validator("groq_model")
    @classmethod
    def approved_groq_model(cls, model: str) -> str:
        if model not in GROQ_MODELS:
            raise ValueError(f"GROQ_MODEL must be one of {sorted(GROQ_MODELS)}")
        return model

    @field_validator("gemini_model")
    @classmethod
    def approved_gemini_model(cls, model: str) -> str:
        if model not in GEMINI_MODELS:
            raise ValueError(f"GEMINI_MODEL must be one of {sorted(GEMINI_MODELS)}")
        return model

    @field_validator("cloudflare_model")
    @classmethod
    def approved_cloudflare_model(cls, model: str) -> str:
        if model not in CLOUDFLARE_MODELS:
            raise ValueError(f"CLOUDFLARE_MODEL must be one of {sorted(CLOUDFLARE_MODELS)}")
        return model


@lru_cache
def get_settings() -> Settings:
    return Settings()
