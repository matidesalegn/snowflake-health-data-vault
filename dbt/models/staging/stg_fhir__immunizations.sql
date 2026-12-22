select
    resource_id                                          as immunization_id,
    {{ fhir_ref_id('resource:patient') }}                as patient_id,
    {{ fhir_ref_id('resource:encounter') }}              as encounter_id,
    {{ fhir_code('resource:vaccineCode') }}              as cvx_code,
    {{ fhir_display('resource:vaccineCode') }}           as vaccine,
    resource:status::string                              as immunization_status,
    {{ fhir_ts('resource:occurrenceDateTime') }}         as occurred_at,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'Immunization'
