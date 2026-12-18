"""Valide que la connexion Snowflake fonctionne de bout en bout."""

from loguru import logger

from extractors.common.snowflake_client import fetch_one

QUERY = """
select
    current_account() as account,
    current_region()  as region,
    current_role()    as role,
    current_version() as version
"""


def main() -> None:
    """Affiche le contexte Snowflake courant."""
    row = fetch_one(QUERY)
    if row is None:
        raise RuntimeError("Aucune ligne retournée par Snowflake")
    account, region, role, version = row
    logger.success("Connexion établie")
    logger.info("Compte   : {}", account)
    logger.info("Région   : {}", region)
    logger.info("Rôle     : {}", role)
    logger.info("Version  : {}", version)


if __name__ == "__main__":
    main()
