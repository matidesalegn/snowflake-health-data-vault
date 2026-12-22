select
    to_varchar(c.condition_hk, 'HEX')                    as condition_key,
    to_varchar(c.patient_hk, 'HEX')                      as patient_key,
    to_varchar(c.encounter_hk, 'HEX')                    as encounter_key,
    to_number(to_char(c.onset_at, 'YYYYMMDD'))           as onset_date_key,
    c.snomed_code,
    c.condition,
    c.category,
    c.clinical_status,
    c.onset_at,
    c.abated_at,
    c.abated_at is null                                  as is_active
from {{ ref('nhl_condition') }} as c
