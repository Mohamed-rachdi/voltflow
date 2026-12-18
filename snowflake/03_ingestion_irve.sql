-- =====================================================================
-- VoltFlow : ingestion de la base nationale consolidee IRVE
--
-- Source : data.gouv.fr, Point d'Acces National transport.data.gouv.fr
--   dataset  685965d0ab901919e14a4a1b
--   resource 4ca78c71-4ea4-475d-bd3a-d4aef88f7bf8  (CSV, ~124 Mo)
--
-- Note : le compte d'essai Snowflake n'autorise pas les External Access
-- Integrations, donc le fichier est depose dans un stage interne depuis
-- le navigateur. Le chargement automatise par Snowpipe est decrit dans
-- 04_ingestion_automatisee.sql et constitue la cible de production.
-- =====================================================================

USE ROLE ACCOUNTADMIN;
USE SCHEMA VOLTFLOW.RAW;

-- Format de lecture : PARSE_HEADER permet a la fois l'inference de
-- schema et le chargement par nom de colonne.
CREATE OR REPLACE FILE FORMAT VOLTFLOW.RAW.FF_CSV_INFER
    TYPE                         = CSV
    PARSE_HEADER                 = TRUE
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    NULL_IF                      = ('', 'NULL', 'null')
    EMPTY_FIELD_AS_NULL          = TRUE
    ENCODING                     = 'UTF8'
    REPLACE_INVALID_CHARACTERS   = TRUE;

CREATE STAGE IF NOT EXISTS VOLTFLOW.RAW.STG_RAW
    DIRECTORY = (ENABLE = TRUE)
    COMMENT   = 'Zone d atterrissage des fichiers sources';

-- Le schema de la table est deduit du fichier : 50 colonnes typees
-- automatiquement, sans DDL ecrit a la main.
CREATE OR REPLACE TABLE VOLTFLOW.RAW.IRVE_STATIQUE
USING TEMPLATE (
    SELECT ARRAY_AGG(OBJECT_CONSTRUCT(*))
    FROM TABLE(
        INFER_SCHEMA(
            LOCATION    => '@VOLTFLOW.RAW.STG_RAW',
            FILE_FORMAT => 'VOLTFLOW.RAW.FF_CSV_INFER',
            IGNORE_CASE => TRUE
        )
    )
);

-- MATCH_BY_COLUMN_NAME : le chargement resiste a un changement d ordre
-- des colonnes en amont.
COPY INTO VOLTFLOW.RAW.IRVE_STATIQUE
FROM @VOLTFLOW.RAW.STG_RAW
PATTERN              = '.*[.]csv'
FILE_FORMAT          = (FORMAT_NAME = 'VOLTFLOW.RAW.FF_CSV_INFER')
MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
ON_ERROR             = 'CONTINUE';

SELECT COUNT(*) AS nb_lignes FROM VOLTFLOW.RAW.IRVE_STATIQUE;
