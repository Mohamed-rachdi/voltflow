# Décisions d'architecture

Ce document consigne les arbitrages structurants du projet. Chaque décision suit le même format : contexte, décision, alternatives écartées, conséquences.

---

## ADR 001 : Snowflake comme entrepôt

**Contexte.** Le projet manipule des données horaires volumineuses et des géométries ponctuelles, avec des pics de calcul très courts lors des runs dbt.

**Décision.** Snowflake, en essai gratuit puis sur un warehouse XS avec auto-suspend à 60 secondes.

**Alternatives écartées.**
- BigQuery : déjà maîtrisé par l'auteur, donc moins démonstratif, et le modèle de facturation à l'octet scanné se prête mal aux runs dbt répétés en développement.
- DuckDB : excellent en local mais ne permet pas de démontrer RBAC, Snowpipe ni Streams and Tasks.

**Conséquences.** Il faut gérer activement les coûts, d'où les resource monitors de l'ADR 004. Les fonctions géospatiales `ST_` remplacent PostGIS, avec une couverture suffisante pour des jointures point dans polygone.

---

## ADR 002 : dbt Core plutôt que dbt Cloud

**Contexte.** Les transformations doivent être testées, documentées et revues en pull request.

**Décision.** dbt Core exécuté par Airflow en production et par GitHub Actions en CI.

**Alternatives écartées.** dbt Cloud, dont l'ordonnanceur ferait doublon avec Airflow et dont la couche gratuite limite le nombre de places.

**Conséquences.** L'orchestration est à écrire, mais le build CI sur schéma éphémère devient possible : chaque pull request construit les modèles modifiés dans un schéma `PR_<numéro>` détruit à la fermeture.

---

## ADR 003 : trois couches et une couche intermediate éphémère

**Contexte.** Le risque classique est de mélanger nettoyage et logique métier dans un modèle unique illisible.

**Décision.** RAW immuable, STAGING en vues de typage, INTERMEDIATE en modèles `ephemeral`, MARTS en tables et modèles incrémentaux.

**Conséquences.** Les modèles `ephemeral` ne consomment aucun stockage et restent compilés dans les marts, ce qui garde le lineage lisible sans multiplier les objets.

---

## ADR 004 : maîtrise des coûts

**Décision.** Un resource monitor par warehouse, suspension à 80 pour cent du quota mensuel, warehouse XS partout, auto-suspend à 60 secondes, clustering uniquement sur la table de faits horaire une fois son volume dépassant le seuil utile.

**Conséquences.** Le coût du projet reste dans l'enveloppe de l'essai gratuit. Les crédits consommés par modèle dbt sont suivis dans un mart dédié alimenté depuis `SNOWFLAKE.ACCOUNT_USAGE`.

---

## ADR 005 : SARIMAX pour la prévision

**Contexte.** La consommation électrique est fortement saisonnière, avec une saisonnalité journalière et hebdomadaire, et dépend de la température.

**Décision.** SARIMAX avec la température comme variable exogène, entraîné par zone de prix.

**Alternatives écartées.** Un modèle de deep learning, dont le coût d'entraînement et la complexité d'industrialisation ne se justifient pas face au gain attendu sur un horizon de 48 heures.

**Conséquences.** Le modèle reste explicable, s'entraîne en quelques secondes et se réentraîne quotidiennement dans le DAG sans infrastructure dédiée.

---

## ADR 006 : idempotence de l'ingestion

**Décision.** Chaque extraction écrit un fichier nommé `<source>/<date_partition>/<run_id>.json.gz` dans un stage interne. Le rejeu d'une même partition remplace les fichiers de cette partition au lieu de dupliquer les lignes.

**Conséquences.** Un backfill Airflow sur trente jours est sûr et rejouable. La colonne `_source_file` de chaque table RAW permet de remonter à l'exécution qui a produit une ligne.
