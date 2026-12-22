{{ config(meta={'apply_source_filter': true}) }}
{{ automate_dv.sat(src_pk='ORGANIZATION_HK', src_hashdiff={'source_column': 'ORGANIZATION_HASHDIFF', 'alias': 'HASHDIFF'},
                   src_payload=['ORGANIZATION_NAME', 'ORGANIZATION_TYPE', 'PHONE', 'ADDRESS_LINE', 'CITY', 'STATE', 'POSTAL_CODE'],
                   src_eff='EFFECTIVE_FROM', src_ldts='LOAD_DATETIME',
                   src_source='RECORD_SOURCE', source_model='hstg_organizations') }}
