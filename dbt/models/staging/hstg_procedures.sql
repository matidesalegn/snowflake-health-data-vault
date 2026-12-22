{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__procedures',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.Procedure'},
    hashed_columns={
        'PROCEDURE_HK': 'PROCEDURE_ID',
        'PATIENT_HK': 'PATIENT_ID',
        'ENCOUNTER_HK': 'ENCOUNTER_ID'
    }) }}
