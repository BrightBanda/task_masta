from functools import lru_cache
from pathlib import Path

from pydantic import SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=Path(__file__).resolve().parents[2] / ".env", extra="ignore"
    )

    kilo_api_key: SecretStr = SecretStr("")
    ai_base_url: str = "https://api.kilo.ai/api/gateway"
    ai_model: str = "kilo-auto/free"
    # When set, clients must send it as a bearer token.
    api_token: SecretStr = SecretStr("")

    @field_validator("ai_model")
    @classmethod
    def free_models_only(cls, model: str) -> str:
        if model != "kilo-auto/free" and not model.endswith(":free"):
            raise ValueError("Only free Kilo models are allowed: kilo-auto/free or an id ending in :free")
        return model


@lru_cache
def get_settings() -> Settings:
    return Settings()
