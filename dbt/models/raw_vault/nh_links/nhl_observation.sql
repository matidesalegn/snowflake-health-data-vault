-- Non-historised link: a clinical event is recorded once and never updated.
{{ automate_dv.nh_link(src_pk='OBSERVATION_HK', src_fk=['PATIENT_HK', 'ENCOUNTER_HK'],
                       src_payload=['OBSERVATION_ID', 'CATEGORY', 'LOINC_CODE', 'OBSERVATION', 'VALUE_NUMERIC', 'UNIT', 'VALUE_TEXT', 'COMPONENT_COUNT'],
                       src_eff='EFFECTIVE_AT', src_ldts='LOAD_DATETIME',
                       src_source='RECORD_SOURCE', source_model='hstg_observations') }}
