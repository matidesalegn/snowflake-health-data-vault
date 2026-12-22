{{ config(materialized='view') }}
-- Encounter with its participants (link) and latest details (satellite).
with details as (
    select * from {{ ref('sat_encounter_details') }}
    qualify row_number() over (partition by encounter_hk order by load_datetime desc) = 1
),
link as (
    select * from {{ ref('link_encounter') }}
    qualify row_number() over (partition by encounter_hk order by load_datetime desc) = 1
)
select
    h.encounter_hk,
    h.encounter_id,
    link.patient_hk,
    link.practitioner_hk,
    link.organization_hk,
    d.encounter_status, d.encounter_class, d.encounter_type_code, d.encounter_type,
    d.reason_code, d.reason, d.started_at, d.ended_at
from {{ ref('hub_encounter') }} as h
join link on link.encounter_hk = h.encounter_hk
join details as d on d.encounter_hk = h.encounter_hk
