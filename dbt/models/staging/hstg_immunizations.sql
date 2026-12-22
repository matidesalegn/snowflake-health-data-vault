{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__immunizations',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.Immunization'},
    hashed_columns={
        'IMMUNIZATION_HK': 'IMMUNIZATION_ID',
        'PATIENT_HK': 'PATIENT_ID',
        'ENCOUNTER_HK': 'ENCOUNTER_ID'
    }) }}
