{{ config(meta={'apply_source_filter': true}) }}
{{ automate_dv.sat(src_pk='ENCOUNTER_HK', src_hashdiff={'source_column': 'ENCOUNTER_HASHDIFF', 'alias': 'HASHDIFF'},
                   src_payload=['ENCOUNTER_STATUS', 'ENCOUNTER_CLASS', 'ENCOUNTER_TYPE_CODE', 'ENCOUNTER_TYPE', 'REASON_CODE', 'REASON', 'STARTED_AT', 'ENDED_AT'],
                   src_eff='EFFECTIVE_FROM', src_ldts='LOAD_DATETIME',
                   src_source='RECORD_SOURCE', source_model='hstg_encounters') }}
