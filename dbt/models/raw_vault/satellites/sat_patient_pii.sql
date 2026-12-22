{{ config(meta={'apply_source_filter': true}) }}
{{ automate_dv.sat(src_pk='PATIENT_HK', src_hashdiff={'source_column': 'PATIENT_PII_HASHDIFF', 'alias': 'HASHDIFF'},
                   src_payload=['MRN', 'SSN', 'DRIVERS_LICENSE', 'PASSPORT', 'NAME_PREFIX', 'GIVEN_NAME', 'FAMILY_NAME', 'BIRTH_DATE', 'PHONE', 'ADDRESS_LINE', 'CITY', 'POSTAL_CODE', 'LATITUDE', 'LONGITUDE'],
                   src_eff='EFFECTIVE_FROM', src_ldts='LOAD_DATETIME',
                   src_source='RECORD_SOURCE', source_model='hstg_patients') }}
