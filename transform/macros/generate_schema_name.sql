{#
    Par defaut dbt concatene le schema cible et le schema personnalise,
    ce qui donnerait STAGING_MARTS. Cette surcharge utilise le schema
    personnalise tel quel, pour que les modeles atterrissent dans
    VOLTFLOW.MARTS et VOLTFLOW.ML.
#}

{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- set default_schema = target.schema -%}

    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}

{%- endmacro %}
