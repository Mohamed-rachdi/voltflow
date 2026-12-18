"""Client Snowflake minimal, utilisé par tous les extracteurs."""

from collections.abc import Iterator
from contextlib import contextmanager
from typing import Any

import snowflake.connector
from loguru import logger
from snowflake.connector.connection import SnowflakeConnection

from extractors.common.config import get_settings


@contextmanager
def snowflake_connection(**overrides: Any) -> Iterator[SnowflakeConnection]:
    """Ouvre une connexion Snowflake et la referme systématiquement."""
    settings = get_settings()
    params: dict[str, Any] = {
        "account": settings.snowflake_account,
        "user": settings.snowflake_user,
        "password": settings.snowflake_password,
        "role": settings.snowflake_role,
        "warehouse": settings.snowflake_warehouse,
        "database": settings.snowflake_database,
        **overrides,
    }
    conn = snowflake.connector.connect(**params)
    logger.debug("Connexion Snowflake ouverte sur {}", settings.snowflake_account)
    try:
        yield conn
    finally:
        conn.close()
        logger.debug("Connexion Snowflake fermée")


def fetch_one(query: str, **overrides: Any) -> tuple[Any, ...] | None:
    """Exécute une requête et retourne la première ligne."""
    with snowflake_connection(**overrides) as conn, conn.cursor() as cur:
        cur.execute(query)
        return cur.fetchone()
