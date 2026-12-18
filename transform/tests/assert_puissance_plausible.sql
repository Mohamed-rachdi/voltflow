-- Une borne en dessous de 1 kW ou au dessus de 400 kW n existe pas
-- physiquement sur le reseau francais. Ce test echoue si la couche
-- de nettoyage a laisse passer une valeur impossible.
--
-- Convention dbt : le test passe si la requete ne renvoie aucune ligne.

select
    pdc_id,
    operateur,
    puissance_kw

from {{ ref('stg_irve_points_de_charge') }}

where puissance_kw is not null
  and (puissance_kw < 1 or puissance_kw > 400)
