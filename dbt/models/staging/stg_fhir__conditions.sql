select
    resource_id                                          as condition_id,
    {{ fhir_ref_id('resource:subject') }}                as patient_id,
    {{ fhir_ref_id('resource:encounter') }}              as encounter_id,
    {{ fhir_code('resource:code') }}                     as snomed_code,
    {{ fhir_display('resource:code') }}                  as condition,
    {{ fhir_code('resource:clinicalStatus') }}           as clinical_status,
    {{ fhir_code('resource:category[0]') }}              as category,
    {{ fhir_ts('resource:onsetDateTime') }}              as onset_at,
    {{ fhir_ts('resource:abatementDateTime') }}          as abated_at,
    {{ fhir_ts('resource:recordedDate') }}               as recorded_at,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'Condition'
