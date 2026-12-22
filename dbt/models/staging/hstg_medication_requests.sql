{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__medication_requests',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.MedicationRequest'},
    hashed_columns={
        'MEDICATION_REQUEST_HK': 'MEDICATION_REQUEST_ID',
        'PATIENT_HK': 'PATIENT_ID',
        'ENCOUNTER_HK': 'ENCOUNTER_ID'
    }) }}
