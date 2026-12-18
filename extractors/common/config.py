"""Configuration centralisée, chargée depuis les variables d'environnement."""

from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Paramètres de connexion et clés d'API du projet."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    snowflake_account: str = Field(alias="SNOWFLAKE_ACCOUNT")
    snowflake_user: str = Field(alias="SNOWFLAKE_USER")
    snowflake_password: str = Field(alias="SNOWFLAKE_PASSWORD")
    snowflake_role: str = Field(default="ACCOUNTADMIN", alias="SNOWFLAKE_ROLE")
    snowflake_warehouse: str = Field(default="WH_DEV", alias="SNOWFLAKE_WAREHOUSE")
    snowflake_database: str = Field(default="VOLTFLOW_DEV", alias="SNOWFLAKE_DATABASE")

    entsoe_api_token: str = Field(default="", alias="ENTSOE_API_TOKEN")


@lru_cache
def get_settings() -> Settings:
    """Retourne une instance unique des paramètres."""
    return Settings()  # type: ignore[call-arg]
