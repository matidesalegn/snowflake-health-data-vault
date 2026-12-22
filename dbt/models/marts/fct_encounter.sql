select
    to_varchar(e.encounter_hk, 'HEX')                               as encounter_key,
    e.encounter_id,
    to_varchar(e.patient_hk, 'HEX')                                 as patient_key,
    to_varchar(e.practitioner_hk, 'HEX')                            as practitioner_key,
    to_varchar(e.organization_hk, 'HEX')                            as organization_key,
    to_number(to_char(e.started_at, 'YYYYMMDD'))                    as start_date_key,
    e.encounter_class,
    e.encounter_type_code,
    e.encounter_type,
    e.reason_code,
    e.reason,
    e.started_at,
    e.ended_at,
    datediff('minute', e.started_at, e.ended_at)                    as duration_minutes,
    e.encounter_class = 'IMP'                                       as is_inpatient,
    r.is_readmitted_30d,
    r.days_to_readmission
from {{ ref('int_encounter_current') }} as e
left join {{ ref('bv_encounter_readmissions') }} as r on r.encounter_hk = e.encounter_hk
