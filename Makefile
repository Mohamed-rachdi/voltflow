.PHONY: help install lint fmt test check-conn dbt-build dbt-docs app clean

help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

install: ## Installe les dépendances et les hooks git
	uv sync
	uv run pre-commit install

lint: ## Vérifie le style du code
	uv run ruff check .
	uv run ruff format --check .

fmt: ## Formate le code
	uv run ruff check . --fix
	uv run ruff format .

test: ## Lance les tests unitaires
	uv run pytest -q

check-conn: ## Valide la connexion Snowflake
	uv run python -m extractors.common.check_connection

dbt-build: ## Construit tous les modèles dbt
	cd transform && uv run dbt build --target dev

dbt-docs: ## Génère et sert la documentation dbt
	cd transform && uv run dbt docs generate && uv run dbt docs serve

app: ## Lance l'application Streamlit
	uv run streamlit run app/main.py

clean: ## Supprime les artefacts de build
	find . -type d -name __pycache__ -exec rm -rf {} + 2>/dev/null || true
	rm -rf .pytest_cache .ruff_cache transform/target transform/logs
