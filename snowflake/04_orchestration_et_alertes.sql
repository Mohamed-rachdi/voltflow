-- =====================================================================
-- VoltFlow : orchestration et supervision
--
-- Une tache Snowflake reconstruit les couches STAGING et MARTS puis
-- execute les 8 tests, tous les jours. Aucune infrastructure externe :
-- pas d ordonnanceur a installer, a surveiller ni a payer.
--
-- Prerequis : le projet dbt doit etre deploye en tant qu objet.
--   SHOW DBT PROJECTS IN DATABASE VOLTFLOW;
-- =====================================================================

USE ROLE ACCOUNTADMIN;

----------------------------------------------------------------------
-- 1. Destinataire des alertes
----------------------------------------------------------------------
CREATE NOTIFICATION INTEGRATION IF NOT EXISTS NI_VOLTFLOW_EMAIL
    TYPE    = EMAIL
    ENABLED = TRUE
    COMMENT = 'Alertes sur echec de build ou donnees perimees';

----------------------------------------------------------------------
-- 2. Tache principale : build complet, modeles puis tests
----------------------------------------------------------------------
-- build et non run : si un test echoue, la tache echoue. La qualite
-- des donnees est donc surveillee en continu, pas seulement au moment
-- ou quelqu un pense a la verifier.
CREATE OR ALTER TASK VOLTFLOW.MARTS.TASK_VOLTFLOW_DBT_BUILD
    WAREHOUSE                                = WH_VOLTFLOW
    SCHEDULE                                 = 'USING CRON 0 6 * * * Europe/Paris'
    USER_TASK_TIMEOUT_MS                     = 1800000
    SUSPEND_TASK_AFTER_NUM_FAILURES          = 3
    COMMENT                                  = 'Reconstruit STAGING et MARTS, puis execute les tests'
AS
    EXECUTE DBT PROJECT VOLTFLOW.MARTS.VOLTFLOW_DBT args='build --target prod';

ALTER TASK VOLTFLOW.MARTS.TASK_VOLTFLOW_DBT_BUILD RESUME;

----------------------------------------------------------------------
-- 3. Alerte sur la fraicheur des donnees
----------------------------------------------------------------------
-- Si la table de faits n a pas ete rafraichie depuis plus de 36 heures,
-- c est que la chaine est cassee quelque part en amont, meme si aucune
-- tache n a formellement echoue.
CREATE OR REPLACE ALERT VOLTFLOW.MARTS.ALERTE_FRAICHEUR
    WAREHOUSE = WH_VOLTFLOW
    SCHEDULE  = 'USING CRON 0 8 * * * Europe/Paris'
    IF (EXISTS (
        SELECT 1
        FROM VOLTFLOW.INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'MARTS'
          AND TABLE_NAME   = 'FCT_COMMUNE_RECHARGE'
          AND LAST_ALTERED < DATEADD('hour', -36, CURRENT_TIMESTAMP())
    ))
    THEN
        CALL SYSTEM$SEND_EMAIL(
            'NI_VOLTFLOW_EMAIL',
            'mohammed.rachdi28@gmail.com',
            'VoltFlow : donnees perimees',
            'La table FCT_COMMUNE_RECHARGE n a pas ete rafraichie depuis plus de 36 heures.'
        );

ALTER ALERT VOLTFLOW.MARTS.ALERTE_FRAICHEUR RESUME;

----------------------------------------------------------------------
-- 4. Supervision
----------------------------------------------------------------------
-- Historique des executions de la tache sur les 7 derniers jours
SELECT
    name,
    state,
    scheduled_time,
    completed_time,
    DATEDIFF('second', query_start_time, completed_time) AS duree_s,
    error_message
FROM TABLE(VOLTFLOW.INFORMATION_SCHEMA.TASK_HISTORY(
    TASK_NAME         => 'TASK_VOLTFLOW_DBT_BUILD',
    SCHEDULED_TIME_RANGE_START => DATEADD('day', -7, CURRENT_TIMESTAMP())
))
ORDER BY scheduled_time DESC;
