# VoltFlow

**Plateforme analytique de bout en bout sur la recharge électrique et la consommation d'énergie en France.**
Ingestion d'APIs publiques, entrepôt Snowflake, transformations dbt, prévision de série temporelle et application Streamlit cartographique, le tout orchestré par Airflow et déployé via GitHub Actions.

![Status](https://img.shields.io/badge/status-in%20progress-yellow)
![Snowflake](https://img.shields.io/badge/Snowflake-29B5E8?logo=snowflake&logoColor=white)
![dbt](https://img.shields.io/badge/dbt-FF694B?logo=dbt&logoColor=white)
![Airflow](https://img.shields.io/badge/Airflow-017CEE?logo=apacheairflow&logoColor=white)
![Streamlit](https://img.shields.io/badge/Streamlit-FF4B4B?logo=streamlit&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-7B42BC?logo=terraform&logoColor=white)
![Python](https://img.shields.io/badge/Python%203.11-3776AB?logo=python&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-green)

---

## Le problème

Le parc de bornes de recharge français dépasse les 150 000 points. Savoir où la demande va croître suppose de croiser trois choses que personne ne publie ensemble : la localisation des bornes, la consommation électrique réelle du réseau et la météo qui la pilote. VoltFlow assemble ces sources dans un entrepôt gouverné, les transforme en modèles testés, et les restitue sous forme de carte et de prévision.

## Ce que le projet démontre

| Domaine | Mise en oeuvre |
|---|---|
| Data Engineering | ELT idempotent et partitionné, ingestion incrémentale, reprise sur erreur |
| Snowflake | RBAC, warehouses dimensionnés, stages, Snowpipe, Streams and Tasks, resource monitors |
| Analytics Engineering | dbt : staging, intermediate, marts, tests, snapshots SCD2, exposures, docs |
| Orchestration | DAG Airflow avec dépendances, retries, SLA et backfill |
| DevOps | Terraform pour l'infra Snowflake, Docker, GitHub Actions CI/CD, pre-commit |
| Data Quality | dbt tests, Elementary, alerting sur anomalies de fraîcheur et de volume |
| Machine Learning | prévision horaire de consommation (SARIMAX), features servies depuis Snowflake |
| Géospatial | fonctions ST_ de Snowflake, jointures spatiales, rendu pydeck |
| FinOps | suivi des crédits Snowflake par warehouse et par modèle dbt |

---

## Architecture

```mermaid
flowchart LR
    subgraph SRC["Sources publiques"]
        A1["data.gouv.fr<br/>Bornes IRVE"]
        A2["ENTSO-E<br/>Conso et production"]
        A3["Open-Meteo<br/>Météo horaire"]
        A4["INSEE<br/>Population communes"]
    end

    subgraph ING["Ingestion"]
        B["Extracteurs Python<br/>Docker, idempotents"]
        C["Stage interne<br/>Snowpipe"]
    end

    subgraph SF["Snowflake"]
        D["RAW<br/>brut, VARIANT"]
        E["STAGING<br/>typé, nettoyé"]
        F["MARTS<br/>faits et dimensions"]
        G["ML<br/>features et prévisions"]
    end

    subgraph SRV["Restitution"]
        H["Streamlit<br/>carte, KPI, prévision"]
        I["dbt docs<br/>lineage"]
        J["Elementary<br/>qualité et alertes"]
    end

    A1 --> B
    A2 --> B
    A3 --> B
    A4 --> B
    B --> C --> D
    D -->|dbt| E -->|dbt| F
    F --> G
    F --> H
    G --> H
    F --> I
    F --> J

    K["Airflow<br/>orchestration"] -.-> B
    K -.-> E
    K -.-> G
    L["Terraform<br/>infra as code"] -.-> SF
    M["GitHub Actions<br/>CI/CD"] -.-> K
    M -.-> H
```

### Couches de données

| Couche | Base Snowflake | Rôle | Matérialisation |
|---|---|---|---|
| RAW | `VOLTFLOW.RAW` | données brutes, aucune transformation, traçabilité par `_loaded_at` et `_source_file` | table |
| STAGING | `VOLTFLOW.STAGING` | typage, renommage, déduplication, un modèle par source | view |
| INTERMEDIATE | `VOLTFLOW.STAGING` | jointures spatiales, agrégats horaires, logique métier réutilisable | ephemeral |
| MARTS | `VOLTFLOW.MARTS` | `fct_consumption_hourly`, `fct_charging_points`, `dim_commune`, `dim_date` | incremental et table |
| ML | `VOLTFLOW.ML` | table de features et sorties de prévision | table |

### Modèle de sécurité Snowflake

Trois rôles fonctionnels, aucun usage d'`ACCOUNTADMIN` en dehors du bootstrap Terraform.

| Rôle | Droits | Utilisé par |
|---|---|---|
| `VOLTFLOW_LOADER` | write sur `RAW` | extracteurs et Snowpipe |
| `VOLTFLOW_TRANSFORMER` | read `RAW`, write `STAGING` et `MARTS` | dbt |
| `VOLTFLOW_REPORTER` | read `MARTS` et `ML` | Streamlit et BI |

---

## Stack

| Brique | Outil | Pourquoi |
|---|---|---|
| Entrepôt | Snowflake | séparation stockage et calcul, support géospatial natif, Streams and Tasks |
| Transformation | dbt Core | tests, lineage et documentation versionnés avec le code |
| Orchestration | Airflow 2 (Docker) | standard du marché, backfill et SLA |
| Infra as code | Terraform (provider Snowflake) | infra reproductible et revue en pull request |
| Application | Streamlit + pydeck | restitution cartographique rapide |
| Qualité | dbt tests + Elementary | tests unitaires de données et détection d'anomalies |
| CI/CD | GitHub Actions | lint, tests, build dbt sur un schéma éphémère, déploiement |
| Packaging | uv + Docker | environnement reproductible, images légères |

---

## Structure du dépôt

```
voltflow/
├── infra/terraform/        # bases, schémas, rôles, warehouses, resource monitors
├── extractors/
│   ├── common/             # client Snowflake, logging, contrats Pydantic
│   ├── irve/               # bornes de recharge data.gouv.fr
│   ├── energy/             # consommation et production ENTSO-E
│   └── weather/            # Open-Meteo
├── transform/              # projet dbt (models, tests, snapshots, macros)
├── orchestration/dags/     # DAGs Airflow
├── ml/                     # entraînement et scoring SARIMAX
├── app/                    # application Streamlit
├── tests/                  # tests unitaires Python
├── docs/                   # architecture, décisions, captures
└── .github/workflows/      # CI et CD
```

---

## Démarrage rapide

Prérequis : Python 3.11, [uv](https://docs.astral.sh/uv/), Docker, un compte Snowflake (l'essai gratuit suffit).

```bash
git clone https://github.com/Mohamed-rachdi/voltflow.git
cd voltflow

uv sync
cp .env.example .env        # renseigner les identifiants Snowflake
make check-conn             # valide la connexion
```

Déployer l'infra Snowflake :

```bash
cd infra/terraform
terraform init
terraform plan
terraform apply
```

Lancer les transformations :

```bash
cd transform
uv run dbt deps
uv run dbt build --target dev
uv run dbt docs generate && uv run dbt docs serve
```

Lancer l'application :

```bash
uv run streamlit run app/main.py
```

---

## Feuille de route

- [x] 1. Fondations : structure du dépôt, environnement reproductible, connexion Snowflake
- [ ] 2. Terraform : bases, schémas, rôles, warehouses, resource monitors
- [ ] 3. Extracteurs Python et chargement RAW idempotent
- [ ] 4. Ingestion automatique : stage, Snowpipe, Streams and Tasks
- [ ] 5. dbt staging : sources, tests de fraîcheur, documentation
- [ ] 6. dbt intermediate et marts : incremental, snapshots SCD2, jointures spatiales
- [ ] 7. Airflow : DAG complet avec retries, SLA et backfill
- [ ] 8. Prévision de consommation : features Snowflake et modèle SARIMAX
- [ ] 9. Application Streamlit : carte, KPI, prévision, déploiement
- [ ] 10. Industrialisation : CI/CD, Elementary, monitoring des coûts

---

## Décisions techniques

Les arbitrages structurants sont consignés dans [`docs/architecture.md`](docs/architecture.md) : pourquoi Snowflake plutôt que BigQuery ici, pourquoi dbt Core plutôt que dbt Cloud, pourquoi SARIMAX plutôt qu'un modèle plus lourd, et comment les coûts restent sous contrôle.

---

## Auteur

**Mohamed Rachdi**, Data Engineer GCP et Data Scientist, certifié Google Professional Data Engineer.
[LinkedIn](https://www.linkedin.com/in/mohamed-rachdi/) · [GitHub](https://github.com/Mohamed-rachdi)
