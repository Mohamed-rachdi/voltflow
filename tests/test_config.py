"""Tests de la couche de configuration."""

import pytest

from extractors.common.config import Settings


def test_settings_reads_environment(monkeypatch: pytest.MonkeyPatch) -> None:
    """Les variables d'environnement alimentent bien les paramètres."""
    monkeypatch.setenv("SNOWFLAKE_ACCOUNT", "abcd-ef123")
    monkeypatch.setenv("SNOWFLAKE_USER", "tester")
    monkeypatch.setenv("SNOWFLAKE_PASSWORD", "secret")

    settings = Settings(_env_file=None)  # type: ignore[call-arg]

    assert settings.snowflake_account == "abcd-ef123"
    assert settings.snowflake_user == "tester"
    assert settings.snowflake_warehouse == "WH_DEV"


def test_settings_requires_account(monkeypatch: pytest.MonkeyPatch) -> None:
    """L'absence de compte Snowflake fait échouer la validation."""
    monkeypatch.delenv("SNOWFLAKE_ACCOUNT", raising=False)
    monkeypatch.setenv("SNOWFLAKE_USER", "tester")
    monkeypatch.setenv("SNOWFLAKE_PASSWORD", "secret")

    with pytest.raises(ValueError):
        Settings(_env_file=None)  # type: ignore[call-arg]
