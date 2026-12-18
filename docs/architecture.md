# Décisions d'architecture

Chaque décision suit le même format : contexte, décision, alternatives écartées, conséquences.

---

## ADR 001 : Snowflake comme entrepôt, et tout le projet à l'intérieur

**Contexte.** Le projet manipule 182 000 lignes géolocalisées et doit produire une application consultable, sans poste de développement configuré.

**Décision.** Tout tourne dans Snowflake : SQL dans Workspaces, transformations avec dbt Projects on Snowflake, restitution avec Streamlit in Snowflake. Aucune installation locale.

**Alternatives écartées.**
- BigQuery, déjà maîtrisé par l'auteur, donc moins démonstratif.
- Une pile locale Docker avec Airflow et dbt Core, qui aurait ajouté une journée de configuration avant la première ligne de données.

**Conséquences.** Pas de Docker ni d'Airflow à montrer. En contrepartie, le projet démontre la maîtrise d'une architecture Snowflake native complète, et il a atteint une application fonctionnelle en quelques heures. L'orchestration passera par Snowflake Tasks.

---

## ADR 002 : schéma inféré plutôt que DDL écrit à la main

**Contexte.** Le fichier source compte 50 colonnes dont les noms et les types peuvent évoluer à chaque republication par data.gouv.fr.

**Décision.** `INFER_SCHEMA` combiné à `CREATE TABLE USING TEMPLATE` déduit la structure du fichier, et `COPY INTO ... MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE` charge par nom de colonne.

**Conséquences.** Un changement d'ordre des colonnes en amont ne casse pas le chargement. Un ajout de colonne demande une seule reconstruction de la table RAW. À noter : `INFER_SCHEMA` ne lit pas le contexte `USE SCHEMA`, ses arguments doivent être pleinement qualifiés.

---

## ADR 003 : trois couches, RAW immuable

**Décision.** RAW immuable, STAGING en vues de typage, MARTS en tables.

**Conséquences.** Corriger une règle de nettoyage se résume à relancer `dbt build`. Si le nettoyage avait eu lieu pendant le chargement, chaque correction aurait exigé un rechargement de 124 Mo, et la valeur d'origine aurait été perdue.

---

## ADR 004 : neutraliser les valeurs douteuses plutôt que supprimer les lignes

**Contexte.** 8 738 points de charge sur 182 178 déclarent une puissance impossible : 8 082 à zéro, 639 entre 430 et 16 000 kW, 17 manifestement saisis en watts.

**Décision.** La puissance est mise à `NULL` quand elle est inexploitable, corrigée quand la conversion watts vers kilowatts donne une valeur plausible, et la décision appliquée est inscrite dans une colonne `qualite_puissance` qui prend cinq valeurs contrôlées par un test.

**Alternative écartée.** Filtrer ces lignes, ce qui aurait retiré 4,8 % des points de la carte et faussé toute analyse de couverture territoriale.

**Conséquences.** Les agrégats de puissance ignorent les valeurs nulles, les comptages de points restent complets, et un analyste peut à tout moment mesurer la part de données reconstruites. Règle générale retenue : ne jamais supprimer une ligne à cause d'une seule colonne fautive.

---

## ADR 005 : surcharge de `generate_schema_name`

**Contexte.** Par défaut, dbt concatène le schéma cible et le schéma personnalisé, ce qui produit `STAGING_MARTS` au lieu de `MARTS`.

**Décision.** Surcharger la macro `generate_schema_name` pour utiliser le schéma personnalisé tel quel.

**Conséquences.** Les modèles atterrissent exactement dans `VOLTFLOW.MARTS`. Le comportement par défaut, pensé pour isoler les développeurs qui partagent un même entrepôt, n'a pas de sens sur un projet mono-utilisateur.

---

## ADR 006 : chargement par stage interne, Snowpipe en cible

**Contexte.** Les *External Access Integrations* ne sont pas disponibles sur un compte d'essai, donc Snowflake ne peut pas appeler l'API de data.gouv.fr.

**Décision.** Le fichier est déposé dans un stage interne depuis le navigateur, puis chargé par `COPY INTO`.

**Conséquences.** Le pipeline est reproductible mais pas encore automatisé. Le passage à Snowpipe sur arrivée de fichier ne modifie aucune couche en aval, puisque la frontière du système reste la table `RAW.IRVE_STATIQUE`. C'est précisément l'intérêt d'avoir isolé l'ingestion.

---

## ADR 007 : lecture seule pour l'application

**Décision.** L'application Streamlit ne requête que `VOLTFLOW.MARTS`, et le rôle `VOLTFLOW_REPORTER` ne dispose d'aucun droit sur `RAW` ni `STAGING`.

**Conséquences.** Une faille dans l'application ne donne accès qu'à des agrégats publics. Cette contrainte oblige aussi à faire porter toute la logique métier par dbt, et non par le code de présentation.
