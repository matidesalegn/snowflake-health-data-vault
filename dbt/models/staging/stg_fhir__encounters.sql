select
    resource_id                                                   as encounter_id,
    {{ fhir_ref_id('resource:subject') }}                         as patient_id,
    {{ fhir_ref_id('resource:participant[0]:individual') }}       as practitioner_id,
    {{ fhir_ref_id('resource:serviceProvider') }}                 as organization_id,
    resource:status::string                                       as encounter_status,
    resource:class:code::string                                   as encounter_class,
    {{ fhir_code('resource:type[0]') }}                           as encounter_type_code,
    {{ fhir_display('resource:type[0]') }}                        as encounter_type,
    {{ fhir_code('resource:reasonCode[0]') }}                     as reason_code,
    {{ fhir_display('resource:reasonCode[0]') }}                  as reason,
    {{ fhir_ts('resource:period:start') }}                        as started_at,
    {{ fhir_ts('resource:period:end') }}                          as ended_at,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'Encounter'
