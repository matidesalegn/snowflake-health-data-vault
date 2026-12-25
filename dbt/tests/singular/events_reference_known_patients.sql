-- Referential integrity across the vault: every clinical event points at a patient hub row.
select 'condition' as event, condition_hk as event_hk from {{ ref('nhl_condition') }} c
  where not exists (select 1 from {{ ref('hub_patient') }} h where h.patient_hk = c.patient_hk)
union all
select 'observation', observation_hk from {{ ref('nhl_observation') }} o
  where not exists (select 1 from {{ ref('hub_patient') }} h where h.patient_hk = o.patient_hk)
union all
select 'medication_request', medication_request_hk from {{ ref('nhl_medication_request') }} m
  where not exists (select 1 from {{ ref('hub_patient') }} h where h.patient_hk = m.patient_hk)
union all
select 'procedure', procedure_hk from {{ ref('nhl_procedure') }} p
  where not exists (select 1 from {{ ref('hub_patient') }} h where h.patient_hk = p.patient_hk)
union all
select 'immunization', immunization_hk from {{ ref('nhl_immunization') }} i
  where not exists (select 1 from {{ ref('hub_patient') }} h where h.patient_hk = i.patient_hk)
