{{ config(meta={'apply_source_filter': true}) }}
{{ automate_dv.sat(src_pk='PATIENT_HK', src_hashdiff={'source_column': 'PATIENT_DEMOGRAPHICS_HASHDIFF', 'alias': 'HASHDIFF'},
                   src_payload=['GENDER', 'BIRTH_SEX', 'RACE', 'ETHNICITY', 'MARITAL_STATUS_CODE', 'MARITAL_STATUS', 'LANGUAGE', 'STATE', 'COUNTRY', 'DECEASED_AT'],
                   src_eff='EFFECTIVE_FROM', src_ldts='LOAD_DATETIME',
                   src_source='RECORD_SOURCE', source_model='hstg_patients') }}
