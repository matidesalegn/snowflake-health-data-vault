{#
  A table whose PHI columns are masked before they hold a single row.

  dbt's own table materialization creates the table with its data and runs the post-hook
  afterwards. The future grant on MARTS gives analysts SELECT the moment the table exists, so
  between the two statements they could read it in clear, on every build. This one works on a
  table beside the live one, in an order that leaves no such moment:

    1. create it empty
    2. tag the PHI columns, which attaches the masking policies
    3. load the rows
    4. swap it with the live table, tags and grants included

  Readers see the previous build, masked, until the swap. If a step fails, the live table is
  untouched and the next build starts the side table again.
#}
{% macro masked_table_sql(live, building, live_exists, compiled_sql) %}
create or replace transient table {{ building }} as
select * from (
{{ compiled_sql }}
) limit 0;
{{ phi_tag_sql(building) | trim }};
begin;
insert into {{ building }}
select * from (
{{ compiled_sql }}
);
commit;
{% if live_exists -%}
alter table {{ building }} swap with {{ live }};
drop table {{ building }}
{%- else -%}
alter table {{ building }} rename to {{ live }}
{%- endif %}
{%- endmacro %}

{% materialization masked_table, adapter='snowflake' %}
    {%- set original_query_tag = set_query_tag() -%}
    {%- set existing = load_cached_relation(this) -%}
    {%- set live = this.incorporate(type='table') -%}
    {%- set building = live.incorporate(path={'identifier': this.identifier ~ '__BUILDING'}) -%}

    {{ run_hooks(pre_hooks) }}

    {%- if existing is not none and not existing.is_table -%}
        {%- do adapter.drop_relation(existing) -%}
        {%- set existing = none -%}
    {%- endif %}

    {% call statement('main') -%}
        {{ masked_table_sql(live, building, existing is not none, compiled_code) }}
    {%- endcall %}

    {{ run_hooks(post_hooks) }}

    {%- do unset_query_tag(original_query_tag) -%}
    {{ return({'relations': [live]}) }}
{% endmaterialization %}
