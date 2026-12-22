-- After batch b002 is loaded, the 128 patients it changed (moves, phone, marital status,
-- deaths) must each have a second satellite version, and nobody else may.
{{ config(severity='error') }}
with versions as (
    select patient_hk, count(*) as pii_versions from {{ ref('sat_patient_pii') }} group by 1
),
demo as (
    select patient_hk, count(*) as demo_versions from {{ ref('sat_patient_demographics') }} group by 1
),
changed as (
    select count(*) as n
    from {{ ref('hub_patient') }} h
    left join versions v using (patient_hk)
    left join demo d using (patient_hk)
    where coalesce(v.pii_versions, 0) > 1 or coalesce(d.demo_versions, 0) > 1
),
b002_loaded as (
    select count(*) > 0 as loaded from {{ source('raw', 'fhir_resources') }} where batch_id = 'b002'
)
select n from changed, b002_loaded
where (b002_loaded.loaded and n <> 128) or (not b002_loaded.loaded and n <> 0)
