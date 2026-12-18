# Contribuer

## Mise en place

```bash
uv sync --all-groups
uv run pre-commit install
cp .env.example .env
make check-conn
```

## Conventions

- Branches : `feat/<sujet>`, `fix/<sujet>`, `chore/<sujet>`
- Commits : [Conventional Commits](https://www.conventionalcommits.org/fr/), par exemple `feat(extractors): ajoute le chargement IRVE`
- Toute pull request doit passer `make lint` et `make test`
- Les modèles dbt sont documentés dans un fichier `.yml` et portent au moins un test

## Couches dbt

| Préfixe | Couche | Matérialisation |
|---|---|---|
| `stg_` | staging | view |
| `int_` | intermediate | ephemeral |
| `fct_` | faits | incremental |
| `dim_` | dimensions | table |
