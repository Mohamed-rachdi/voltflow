{{ config(materialized='table', schema='MARTS') }}

{#
    Grain : une commune (code INSEE).
    Table de faits principale pour l analyse de couverture territoriale.
#}

with stations as (

    select * from {{ ref('dim_station') }}

)

select
    code_insee,

    count(*)                             as nb_stations,
    sum(nb_points_de_charge)             as nb_points_de_charge,
    sum(nb_ultra_rapide)                 as nb_points_ultra_rapide,

    round(100.0 * sum(nb_ultra_rapide)
          / nullif(sum(nb_points_de_charge), 0), 1) as pct_ultra_rapide,

    round(max(puissance_max_kw), 1)      as puissance_max_kw,
    round(avg(puissance_moyenne_kw), 1)  as puissance_moyenne_kw,

    avg(longitude)                       as longitude,
    avg(latitude)                        as latitude

from stations
where code_insee is not null
group by code_insee
