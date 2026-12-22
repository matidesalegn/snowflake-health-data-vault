select
    resource_id                                                  as medication_request_id,
    {{ fhir_ref_id('resource:subject') }}                        as patient_id,
    {{ fhir_ref_id('resource:encounter') }}                      as encounter_id,
    {{ fhir_ref_id('resource:requester') }}                      as practitioner_id,
    {{ fhir_code('resource:medicationCodeableConcept') }}        as rxnorm_code,
    {{ fhir_display('resource:medicationCodeableConcept') }}     as medication,
    resource:status::string                                      as request_status,
    resource:intent::string                                      as intent,
    {{ fhir_ts('resource:authoredOn') }}                         as authored_at,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'MedicationRequest'
