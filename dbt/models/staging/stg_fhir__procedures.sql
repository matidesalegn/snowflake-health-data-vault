select
    resource_id                                          as procedure_id,
    {{ fhir_ref_id('resource:subject') }}                as patient_id,
    {{ fhir_ref_id('resource:encounter') }}              as encounter_id,
    {{ fhir_code('resource:code') }}                     as snomed_code,
    {{ fhir_display('resource:code') }}                  as procedure_name,
    resource:status::string                              as procedure_status,
    coalesce({{ fhir_ts('resource:performedPeriod:start') }}, {{ fhir_ts('resource:performedDateTime') }}) as performed_at,
    {{ fhir_ts('resource:performedPeriod:end') }}        as performed_end_at,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'Procedure'
