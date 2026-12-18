{{ config(materialized='table', schema='MARTS') }}

{#
    Grain : une station de recharge.
    Les coordonnees sont moyennees car les points d une meme station
    portent parfois des decimales legerement differentes.
#}

with pdc as (

    select * from {{ ref('stg_irve_points_de_charge') }}

)

select
    station_id,
    max(station_nom)                                as station_nom,
    max(operateur)                                  as operateur,
    max(enseigne)                                   as enseigne,
    max(code_insee)                                 as code_insee,

    avg(longitude)                                  as longitude,
    avg(latitude)                                   as latitude,

    count(*)                                        as nb_points_de_charge,
    max(puissance_kw)                               as puissance_max_kw,
    round(avg(puissance_kw), 1)                     as puissance_moyenne_kw,
    count_if(categorie_puissance = 'ultra_rapide')  as nb_ultra_rapide,

    min(date_mise_en_service)                       as date_mise_en_service,
    boolor_agg(dans_france_metropolitaine)          as dans_france_metropolitaine

from pdc
where station_id is not null
group by station_id
