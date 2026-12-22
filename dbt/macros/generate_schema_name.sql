{# Use the configured schema name as is (STAGING, RAW_VAULT, ...) instead of
   prefixing it with the target schema. The schemas are created by Terraform. #}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}{{ target.schema }}{%- else -%}{{ custom_schema_name | trim | upper }}{%- endif -%}
{%- endmacro %}
