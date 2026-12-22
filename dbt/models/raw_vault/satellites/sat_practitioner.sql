{{ config(meta={'apply_source_filter': true}) }}
{{ automate_dv.sat(src_pk='PRACTITIONER_HK', src_hashdiff={'source_column': 'PRACTITIONER_HASHDIFF', 'alias': 'HASHDIFF'},
                   src_payload=['NPI', 'NAME_PREFIX', 'GIVEN_NAME', 'FAMILY_NAME', 'GENDER', 'CITY', 'STATE'],
                   src_eff='EFFECTIVE_FROM', src_ldts='LOAD_DATETIME',
                   src_source='RECORD_SOURCE', source_model='hstg_practitioners') }}
