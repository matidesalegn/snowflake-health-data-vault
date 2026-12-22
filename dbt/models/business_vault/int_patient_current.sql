{{ config(materialized='view') }}
-- Current state of each patient: the latest row of both patient satellites. This is the
-- source of the SCD2 snapshot and of dim_patient.
with pii as (
    select * from {{ ref('sat_patient_pii') }}
    qualify row_number() over (partition by patient_hk order by load_datetime desc) = 1
),
demo as (
    select * from {{ ref('sat_patient_demographics') }}
    qualify row_number() over (partition by patient_hk order by load_datetime desc) = 1
)
select
    h.patient_hk,
    to_varchar(h.patient_hk, 'HEX')                          as patient_key,
    h.patient_id,
    pii.mrn, pii.ssn, pii.drivers_license, pii.passport,
    pii.name_prefix, pii.given_name, pii.family_name, pii.birth_date,
    pii.phone, pii.address_line, pii.city, pii.postal_code, pii.latitude, pii.longitude,
    demo.gender, demo.birth_sex, demo.race, demo.ethnicity,
    demo.marital_status_code, demo.marital_status, demo.language, demo.state, demo.country,
    demo.deceased_at,
    demo.deceased_at is not null                             as is_deceased,
    greatest(pii.effective_from, demo.effective_from)        as effective_from,
    greatest(pii.load_datetime, demo.load_datetime)          as load_datetime
from {{ ref('hub_patient') }} as h
left join pii on pii.patient_hk = h.patient_hk
left join demo on demo.patient_hk = h.patient_hk
