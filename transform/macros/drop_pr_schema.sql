{#
    Supprime le schema ephemere cree par une pull request.
    Appele en fin de job CI, meme si le build a echoue, pour ne
    jamais laisser trainer de schemas orphelins dans l entrepot.
#}

{% macro drop_pr_schema(schema) %}
    {% set requete %}
        drop schema if exists {{ target.database }}.{{ schema }} cascade
    {% endset %}
    {% do run_query(requete) %}
    {{ log("Schema " ~ schema ~ " supprime", info=True) }}
{% endmacro %}
