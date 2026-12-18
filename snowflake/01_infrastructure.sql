-- =====================================================================
-- VoltFlow : infrastructure Snowflake
-- Warehouse, base de donnees, couches
-- Idempotent : rejouable sans effet de bord
-- =====================================================================

USE ROLE ACCOUNTADMIN;

CREATE WAREHOUSE IF NOT EXISTS WH_VOLTFLOW
    WAREHOUSE_SIZE      = XSMALL
    AUTO_SUSPEND        = 60
    AUTO_RESUME         = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT             = 'VoltFlow : calcul ELT et BI';

CREATE DATABASE IF NOT EXISTS VOLTFLOW
    COMMENT = 'Plateforme analytique recharge electrique et energie';

USE DATABASE VOLTFLOW;

CREATE SCHEMA IF NOT EXISTS RAW     COMMENT = 'Donnees brutes, aucune transformation';
CREATE SCHEMA IF NOT EXISTS STAGING COMMENT = 'Typage, nettoyage, deduplication';
CREATE SCHEMA IF NOT EXISTS MARTS   COMMENT = 'Faits et dimensions';
CREATE SCHEMA IF NOT EXISTS ML      COMMENT = 'Features et previsions';
CREATE SCHEMA IF NOT EXISTS UTIL    COMMENT = 'Network rules, secrets, acces externe';

SHOW SCHEMAS IN DATABASE VOLTFLOW;
