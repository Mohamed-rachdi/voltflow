# VoltFlow

**Plateforme analytique de bout en bout sur l'infrastructure de recharge électrique en France, construite entièrement dans Snowflake.**

Ingestion de la base nationale consolidée IRVE, entrepôt en couches, transformations dbt testées, et application Streamlit cartographique.

![Snowflake](https://img.shields.io/badge/Snowflake-29B5E8?logo=snowflake&logoColor=white)
![dbt](https://img.shields.io/badge/dbt-FF694B?logo=dbt&logoColor=white)
![Streamlit](https://img.shields.io/badge/Streamlit-FF4B4B?logo=streamlit&logoColor=white)
![Python](https://img.shields.io/badge/Python%203.11-3776AB?logo=python&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-green)

---

## Le problème

Le parc français de recharge électrique dépasse les 180 000 points. Savoir où la demande va croître suppose de croiser la localisation des bornes, la consommation réelle du réseau et la météo qui la pilote. Personne ne publie ces trois choses ensemble. VoltFlow les assemble dans un entrepôt gouverné, les transforme en modèles testés, et les restitue sous forme de carte.

## Résultats

Chiffres produits par le pipeline sur la base consolidée du 18 décembre 2026.

| Indicateur | Valeur |
|---|---|
| Points de charge chargés | **182 180** |
| Points après déduplication | **182 178** |
| Stations distinctes | **54 034** |
| Communes couvertes | **10 129** sur 34 945, soit **29 %** |
| Puissance médiane par station | **22 kW** |
| Points ultra rapides (≥ 150 kW) | **31 462**, soit 17,3 % |

### Qualité de la source

L'audit de la puissance déclarée, porté par un test dbt dédié, révèle que **4,8 % des points publient une puissance inexploitable** :

| Diagnostic | Points | Part |
|---|---|---|
| Valeur exploitable | 173 440 | 95,2 % |
| Champ non rempli, déclaré à 0 | 8 082 | 4,4 % |
| Valeur aberrante (430 à 16 000 kW) | 639 | 0,35 % |
| Saisie en watts, corrigée automatiquement | 17 | 0,01 % |

Aucune ligne n'est supprimée. La valeur est neutralisée et la décision tracée dans une colonne `qualite_puissance`, ce qui préserve la couverture géographique : écarter ces lignes aurait fait disparaître 8 721 points de la carte.

---

## Aperçu

![Carte des stations de recharge](docs/images/carte_streamlit.png)

Application Streamlit in Snowflake : 54 034 stations filtrables par opérateur et par puissance, colorées par catégorie de puissance et servies depuis la couche MARTS en lecture seule. La densité fait apparaître l'Île-de-France, l'axe rhodanien et le littoral méditerranéen.

---

## Architecture

```mermaid
flowchart LR
    A["data.gouv.fr<br/>Base nationale IRVE<br/>124 Mo, 50 colonnes"]

    subgraph SF["Snowflake"]
        direction LR
        B["Stage interne<br/>STG_RAW"]
        C["RAW<br/>schéma inféré"]
        D["STAGING<br/>vue typée et dédoublonnée"]
        E["MARTS<br/>dim_station<br/>fct_commune_recharge"]
    end

    F["Streamlit in Snowflake<br/>carte, KPI, filtres"]

    A -->|upload| B
    B -->|COPY INTO| C
    C -->|dbt| D
    D -->|dbt| E
    E --> F
```

### Couches

| Couche | Rôle | Matérialisation | Volume |
|---|---|---|---|
| `RAW` | données brutes, aucune transformation | table | 182 180 lignes |
| `STAGING` | typage, nettoyage, déduplication | view | 182 178 lignes |
| `MARTS` | faits et dimensions | table | 54 034 stations, 10 129 communes |

La règle est stricte : **on ne touche jamais à RAW**. Corriger une règle de nettoyage revient à reconstruire STAGING, sans retélécharger ni recharger quoi que ce soit.

### Modèle de sécurité

Trois rôles fonctionnels, aucun composant ne tourne sous `ACCOUNTADMIN` en dehors du bootstrap.

| Rôle | Droits | Utilisé par |
|---|---|---|
| `VOLTFLOW_LOADER` | écriture sur `RAW` | ingestion |
| `VOLTFLOW_TRANSFORMER` | lecture `RAW`, écriture `STAGING` et `MARTS` | dbt |
| `VOLTFLOW_REPORTER` | lecture `MARTS` seule | application Streamlit |

L'application ne peut structurellement pas lire les données brutes.

### Maîtrise des coûts

Warehouse XS, `AUTO_SUSPEND` à 60 secondes, `INITIALLY_SUSPENDED`. L'ensemble du pipeline, chargement de 124 Mo compris, consomme moins de 5 crédits.

---

## Tests dbt

Huit tests s'exécutent à chaque `dbt build`.

| Test | Type | Objet |
|---|---|---|
| `unique` et `not_null` sur `pdc_id` | générique | garantit le grain d'une ligne par point de charge |
| `not_null` sur `station_id` | générique | aucun point orphelin |
| `accepted_values` sur `categorie_puissance` | générique | verrouille le vocabulaire métier |
| `not_null` et `accepted_values` sur `qualite_puissance` | générique | chaque décision de nettoyage est tracée |
| `assert_puissance_plausible` | singulier | échoue si une puissance impossible survit au nettoyage |

C'est ce dernier test qui a mis au jour les 8 738 valeurs douteuses de la source.

---

## CI/CD

Les pipelines sont traités comme du code applicatif : versionnés, testés à chaque modification, déployés sans intervention manuelle.

### Intégration continue, à chaque push et chaque pull request

| Étape | Outil | Ce qui est vérifié |
|---|---|---|
| Lint SQL | sqlfluff | style et syntaxe des scripts d'infrastructure |
| Lint Python | ruff | code de l'application Streamlit |
| Validation YAML | PyYAML | sources, schémas et manifestes |
| Build et tests de données | dbt build | les 5 modèles et les 8 tests, sur un schéma `PR_<numéro>` isolé |

Le schéma éphémère est détruit en fin de job, y compris si le build échoue. Une donnée hors norme fait échouer la pull request, au même titre qu'un test unitaire.

### Déploiement continu, après fusion sur `main`

```
main ──> dev : snow dbt deploy + build        (automatique)
          │
          └──> production                      (validation manuelle)
                 ├── snow dbt execute build --target prod
                 ├── snow streamlit deploy
                 └── reprise de la tâche planifiée
```

L'environnement `production` de GitHub exige l'approbation d'un relecteur avant de démarrer. Ni le projet dbt ni l'application ne sont jamais déployés à la main depuis Snowsight.

### Orchestration et supervision

Une tâche Snowflake reconstruit les couches et rejoue les tests chaque jour à 6 h. Elle se suspend d'elle-même après trois échecs consécutifs. Une alerte distincte surveille la fraîcheur de la table de faits et envoie un e-mail si elle dépasse 36 heures.

Tout est dans [`snowflake/04_orchestration_et_alertes.sql`](snowflake/04_orchestration_et_alertes.sql).

### Secrets à configurer

`SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER` et `SNOWFLAKE_PASSWORD` dans Settings → Secrets and variables → Actions. Sans eux, le job de lint tourne quand même et le job de données est ignoré proprement.

---

## Structure du dépôt

```
voltflow/
├── snowflake/
│   ├── 01_infrastructure.sql       # warehouse, base, schémas
│   ├── 02_roles_et_droits.sql      # RBAC, moindre privilège
│   ├── 03_ingestion_irve.sql       # stage, INFER_SCHEMA, COPY INTO
│   └── 04_orchestration_et_alertes.sql
├── transform/                      # projet dbt
│   ├── models/
│   │   ├── sources.yml
│   │   ├── stg_irve_points_de_charge.sql
│   │   ├── stg_irve_points_de_charge.yml
│   │   ├── dim_station.sql
│   │   └── fct_commune_recharge.sql
│   ├── macros/generate_schema_name.sql
│   └── tests/assert_puissance_plausible.sql
├── app/
│   ├── voltflow_app.py             # Streamlit in Snowflake
│   └── snowflake.yml               # manifeste de déploiement CLI
├── docs/architecture.md            # décisions techniques
└── .github/workflows/
    ├── ci.yml                      # lint + dbt build sur schéma éphémère
    └── cd.yml                      # déploiement dev puis prod
```

---

## Reproduire le projet

Prérequis : un compte Snowflake, l'essai gratuit suffit.

1. Exécuter `snowflake/01_infrastructure.sql` puis `02_roles_et_droits.sql` dans une feuille SQL.
2. Télécharger la [base nationale consolidée IRVE](https://www.data.gouv.fr/fr/datasets/r/4ca78c71-4ea4-475d-bd3a-d4aef88f7bf8) et la déposer dans le stage `VOLTFLOW.RAW.STG_RAW`.
3. Exécuter `snowflake/03_ingestion_irve.sql`.
4. Créer un projet dbt dans Snowflake Workspaces à partir du dossier `transform/`, puis lancer `dbt build`.
5. Créer une application Streamlit à partir de `app/voltflow_app.py`.

### Note sur l'ingestion

Le compte d'essai Snowflake n'autorise pas les *External Access Integrations*, donc Snowflake ne peut pas appeler l'API de data.gouv.fr lui-même. Le fichier est déposé manuellement dans un stage interne. La cible de production reste un chargement automatisé par Snowpipe sur arrivée de fichier, qui ne change rien aux couches situées en aval.

---

## Feuille de route

- [x] Infrastructure Snowflake et modèle de rôles
- [x] Ingestion de la base IRVE, 182 180 points
- [x] Couche STAGING dbt avec 8 tests
- [x] Couche MARTS, stations et communes
- [x] Application Streamlit cartographique
- [ ] Consommation électrique régionale, source éCO2mix
- [ ] Température horaire, source Open-Meteo
- [ ] Jointure spatiale et analyse de couverture par densité de population
- [ ] Prévision de consommation par SARIMAX
- [x] Orchestration par Snowflake Tasks, alertes de fraîcheur
- [x] CI/CD GitHub Actions, déploiement dbt et Streamlit par la CLI Snowflake

---

## Décisions techniques

Les arbitrages structurants sont consignés dans [`docs/architecture.md`](docs/architecture.md).

---

## Auteur

**Mohamed Rachdi**, Data Engineer GCP et Data Scientist, certifié Google Professional Data Engineer.
[LinkedIn](https://www.linkedin.com/in/mohamed-rachdi/) · [GitHub](https://github.com/Mohamed-rachdi)
