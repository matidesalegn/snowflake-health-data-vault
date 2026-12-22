-- No patient in staging is missing from the hub (the hub is insert-only, so the reverse can
-- legitimately happen only after a source deletes a patient, which this data never does).
select s.patient_id
from {{ ref('stg_fhir__patients') }} as s
left join {{ ref('hub_patient') }} as h on h.patient_id = s.patient_id
where h.patient_hk is null
