{{ config(materialized='view') }}

with source as (

    select * from {{ source('raw', 'irve_statique') }}

),

renomme as (

    select
        trim(to_varchar(id_pdc_itinerance))                      as pdc_id,
        trim(to_varchar(id_station_itinerance))                  as station_id,
        nullif(trim(to_varchar(nom_station)), '')                as station_nom,
        nullif(trim(to_varchar(nom_operateur)), '')              as operateur,
        nullif(trim(to_varchar(nom_enseigne)), '')               as enseigne,
        lpad(nullif(trim(to_varchar(code_insee_commune)), ''), 5, '0') as code_insee,

        try_to_double(to_varchar(puissance_nominale))            as puissance_brute,
        try_to_number(to_varchar(nbre_pdc))                      as nb_pdc_station,

        try_to_double(to_varchar(consolidated_longitude))        as longitude,
        try_to_double(to_varchar(consolidated_latitude))         as latitude,

        try_to_date(to_varchar(date_mise_en_service))            as date_mise_en_service,
        try_to_date(to_varchar(date_maj))                        as date_maj,

        upper(nullif(trim(to_varchar(condition_acces)), ''))     as condition_acces,
        try_to_boolean(to_varchar(gratuit))                      as est_gratuit,
        try_to_boolean(to_varchar(prise_type_combo_ccs))         as prise_ccs,
        try_to_boolean(to_varchar(prise_type_2))                 as prise_type_2,

        current_timestamp()                         as _loaded_at,
        'data.gouv.fr/base-nationale-irve-statique' as _source_file

    from source

),

{#
    8 082 points declarent une puissance de 0 : il s agit d un champ non
    rempli, pas d une borne sans puissance. 656 points depassent 400 kW,
    dont une partie est saisie en watts. On ne supprime aucune ligne :
    la valeur est neutralisee et la decision est tracee dans
    qualite_puissance, ce qui garde la couverture geographique intacte.
#}

nettoye as (

    select
        *,

        case
            when puissance_brute is null                  then null
            when puissance_brute < 1                      then null
            when puissance_brute <= 400                   then puissance_brute
            when puissance_brute / 1000 between 1 and 400 then puissance_brute / 1000
            else null
        end as puissance_kw,

        case
            when puissance_brute is null                  then 'manquante'
            when puissance_brute < 1                      then 'non_renseignee'
            when puissance_brute <= 400                   then 'valide'
            when puissance_brute / 1000 between 1 and 400 then 'corrigee_watts'
            else 'aberrante'
        end as qualite_puissance

    from renomme

),

enrichi as (

    select
        *,

        case
            when puissance_kw is null then 'inconnue'
            when puissance_kw >= 150  then 'ultra_rapide'
            when puissance_kw >=  50  then 'rapide'
            when puissance_kw >=  22  then 'accelere'
            else 'normal'
        end as categorie_puissance,

        longitude between -5.3 and  9.7
        and latitude  between 41.3 and 51.2
            as dans_france_metropolitaine

    from nettoye

)

select *
from enrichi
where pdc_id is not null
qualify row_number() over (
    partition by pdc_id
    order by date_maj desc nulls last
) = 1
