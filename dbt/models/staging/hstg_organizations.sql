{{ config(materialized='view') }}
{{ automate_dv.stage(
    include_source_columns=true,
    source_model='stg_fhir__organizations',
    derived_columns={'RECORD_SOURCE': '!synthea.fhir.Organization'},
    hashed_columns={
        'ORGANIZATION_HK': 'ORGANIZATION_ID',
        'ORGANIZATION_HASHDIFF': {'is_hashdiff': true,
            'columns': ['ORGANIZATION_NAME', 'ORGANIZATION_TYPE', 'PHONE', 'ADDRESS_LINE', 'CITY', 'STATE', 'POSTAL_CODE']}
    }) }}
