{#
  Post-hook: set the GOVERNANCE.PHI tag on every column whose `meta.phi` names a category.
  The tag carries the masking policies (infra/terraform/governance.tf), so tagging is all it
  takes to mask a column for analysts. Columns without `meta.phi` are left alone, and a model
  with no PHI columns runs no statement.
#}
{% macro apply_phi_tags() %}
    {%- set statements = [] -%}
    {%- for name, col in model.columns.items() -%}
        {%- set category = (col.meta or {}).get('phi') -%}
        {%- if category -%}
            {%- do statements.append(
                "alter table " ~ this ~ " modify column " ~ adapter.quote(name | upper)
                ~ " set tag " ~ target.database ~ ".GOVERNANCE.PHI = '" ~ category ~ "'"
            ) -%}
        {%- endif -%}
    {%- endfor -%}
    {%- if statements -%}{{ statements | join(';\n') }}{%- else -%}select 1{%- endif -%}
{% endmacro %}
