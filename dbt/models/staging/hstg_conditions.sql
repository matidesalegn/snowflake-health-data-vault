{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__conditions',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.Condition'},
    hashed_columns={
        'CONDITION_HK': 'CONDITION_ID',
        'PATIENT_HK': 'PATIENT_ID',
        'ENCOUNTER_HK': 'ENCOUNTER_ID'
    }) }}
