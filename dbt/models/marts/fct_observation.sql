-- Numeric observations (vital signs, labs, scores). Coded and component-only observations
-- stay in the vault.
select
    to_varchar(o.observation_hk, 'HEX')                  as observation_key,
    to_varchar(o.patient_hk, 'HEX')                      as patient_key,
    to_varchar(o.encounter_hk, 'HEX')                    as encounter_key,
    to_number(to_char(o.effective_at, 'YYYYMMDD'))       as date_key,
    o.category,
    o.loinc_code,
    o.observation,
    o.value_numeric,
    o.unit,
    o.effective_at
from {{ ref('nhl_observation') }} as o
where o.value_numeric is not null
