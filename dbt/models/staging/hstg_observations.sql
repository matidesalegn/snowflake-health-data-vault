{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__observations',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.Observation'},
    hashed_columns={
        'OBSERVATION_HK': 'OBSERVATION_ID',
        'PATIENT_HK': 'PATIENT_ID',
        'ENCOUNTER_HK': 'ENCOUNTER_ID'
    }) }}
