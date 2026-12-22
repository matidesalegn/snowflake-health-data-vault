select
    to_varchar(m.medication_request_hk, 'HEX')           as medication_request_key,
    to_varchar(m.patient_hk, 'HEX')                      as patient_key,
    to_varchar(m.encounter_hk, 'HEX')                    as encounter_key,
    to_number(to_char(m.authored_at, 'YYYYMMDD'))        as date_key,
    m.rxnorm_code,
    m.medication,
    m.request_status,
    m.authored_at
from {{ ref('nhl_medication_request') }} as m
