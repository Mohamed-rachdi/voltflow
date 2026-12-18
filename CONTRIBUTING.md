# Contribuer

## Conventions de nommage dbt

| Préfixe | Couche | Matérialisation | Grain |
|---|---|---|---|
| `stg_` | staging | view | identique à la source |
| `dim_` | dimension | table | une entité |
| `fct_` | fait | table | une observation |

## Règles

- Tout modèle est documenté dans un fichier `.yml` et porte au moins un test.
- Aucune transformation métier dans RAW. Aucun accès direct à RAW en dehors des modèles `stg_`.
- Un modèle `stg_` ne fait jamais de jointure : il type, renomme, dédoublonne.
- Les valeurs douteuses sont neutralisées et tracées, jamais filtrées silencieusement.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/fr/), par exemple `feat(marts): ajoute la dimension station`.
