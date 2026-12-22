{{ config(
    materialized='dynamic_table',
    snowflake_warehouse='HV_TRANSFORM_WH',
    target_lag='1 day',
    refresh_mode='INCREMENTAL',
    initialize='ON_CREATE'
) }}
-- Daily encounter volume by class and organization, kept fresh by Snowflake itself
-- (incremental refresh, at most a day behind the raw vault). No PHI.
-- It reads the raw vault, not fct_encounter: dbt rebuilds table models with CREATE OR
-- REPLACE, which drops change tracking, and an incremental dynamic table needs it. The
-- raw vault is insert-only (incremental models), so its change tracking survives every run.
with details as (
    select encounter_hk, encounter_class, started_at, ended_at
    from {{ ref('sat_encounter_details') }}
    qualify row_number() over (partition by encounter_hk order by load_datetime desc) = 1
),
link as (
    select encounter_hk, organization_hk
    from {{ ref('link_encounter') }}
    qualify row_number() over (partition by encounter_hk order by load_datetime desc) = 1
)
select
    to_number(to_char(d.started_at, 'YYYYMMDD'))         as start_date_key,
    d.started_at::date                                   as encounter_date,
    to_varchar(l.organization_hk, 'HEX')                 as organization_key,
    d.encounter_class,
    count(*)                                             as encounters,
    avg(datediff('minute', d.started_at, d.ended_at))    as avg_duration_minutes
from details as d
join link as l on l.encounter_hk = d.encounter_hk
group by all
