{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__encounters',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.Encounter'},
    hashed_columns={
        'ENCOUNTER_HK': 'ENCOUNTER_ID',
        'PATIENT_HK': 'PATIENT_ID',
        'PRACTITIONER_HK': 'PRACTITIONER_ID',
        'ORGANIZATION_HK': 'ORGANIZATION_ID',
        'ENCOUNTER_LINK_HK': ['ENCOUNTER_ID', 'PATIENT_ID', 'PRACTITIONER_ID', 'ORGANIZATION_ID'],
        'ENCOUNTER_HASHDIFF': {'is_hashdiff': true,
            'columns': ['ENCOUNTER_STATUS', 'ENCOUNTER_CLASS', 'ENCOUNTER_TYPE_CODE', 'ENCOUNTER_TYPE',
                        'REASON_CODE', 'REASON', 'STARTED_AT', 'ENDED_AT']}
    }) }}
