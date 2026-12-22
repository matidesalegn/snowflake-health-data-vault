-- Keeps every observation; numeric value is null for coded or component-only observations
-- (for example blood pressure, whose systolic and diastolic values are components).
select
    resource_id                                          as observation_id,
    {{ fhir_ref_id('resource:subject') }}                as patient_id,
    {{ fhir_ref_id('resource:encounter') }}              as encounter_id,
    {{ fhir_code('resource:category[0]') }}              as category,
    {{ fhir_code('resource:code') }}                     as loinc_code,
    {{ fhir_display('resource:code') }}                  as observation,
    resource:valueQuantity:value::float                  as value_numeric,
    resource:valueQuantity:unit::string                  as unit,
    {{ fhir_display('resource:valueCodeableConcept') }}  as value_text,
    array_size(resource:component)                       as component_count,
    {{ fhir_ts('resource:effectiveDateTime') }}          as effective_at,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'Observation'
