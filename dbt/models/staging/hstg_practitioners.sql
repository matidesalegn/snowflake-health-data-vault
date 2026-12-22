{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__practitioners',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.Practitioner'},
    hashed_columns={
        'PRACTITIONER_HK': 'PRACTITIONER_ID',
        'PRACTITIONER_HASHDIFF': {'is_hashdiff': true,
            'columns': ['NPI', 'NAME_PREFIX', 'GIVEN_NAME', 'FAMILY_NAME', 'GENDER', 'CITY', 'STATE']}
    }) }}
