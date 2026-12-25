{#
  Set the GOVERNANCE.PHI tag on every column whose `meta.phi` names a category. The tag carries
  the masking policies (infra/terraform/governance.tf), so tagging is all it takes to mask a
  column for analysts. Columns without `meta.phi` are left alone.
#}
{% macro phi_tag_sql(relation) %}
    {%- set statements = [] -%}
    {%- for name, col in model.columns.items() -%}
        {%- set category = (col.meta or {}).get('phi') -%}
        {%- if category -%}
            {%- do statements.append(
                "alter table " ~ relation ~ " modify column " ~ adapter.quote(name | upper)
                ~ " set tag " ~ target.database ~ ".GOVERNANCE.PHI = '" ~ category ~ "'"
            ) -%}
        {%- endif -%}
    {%- endfor -%}
    {{ statements | join(';\n') }}
{%- endmacro %}

{# Post-hook. A model with no PHI columns runs a harmless `select 1`. #}
{% macro apply_phi_tags() %}
    {%- set tags = phi_tag_sql(this) | trim -%}
    {{ tags if tags else 'select 1' }}
{%- endmacro %}
