from functools import lru_cache
from pathlib import Path

from pydantic import SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# Models that passed the latency and accuracy benchmark on a free tier.
GROQ_MODELS = {"openai/gpt-oss-120b", "openai/gpt-oss-20b", "qwen/qwen3.8-27b"}
GEMINI_MODELS = {"gemini-3.5-flash-lite", "gemini-3.1-flash-lite"}


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=Path(__file__).resolve().parents[2] / ".env", extra="ignore"
    )

    # One key, or several separated by commas.
    groq_api_keys: SecretStr = SecretStr("")
    groq_model: str = "openai/gpt-oss-120b"
    gemini_api_key: SecretStr = SecretStr("")
    gemini_model: str = "gemini-3.5-flash-lite"
    # Last resort, free models only. Slow compared with the others.
    kilo_api_key: SecretStr = SecretStr("")
    kilo_model: str = "kilo-auto/free"
    # When set, clients must send it as a bearer token.
    api_token: SecretStr = SecretStr("")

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

    @field_validator("kilo_model")
    @classmethod
    def free_kilo_model(cls, model: str) -> str:
        if model != "kilo-auto/free" and not model.endswith(":free"):
            raise ValueError("KILO_MODEL must be kilo-auto/free or end in :free")
        return model


@lru_cache
def get_settings() -> Settings:
    return Settings()
