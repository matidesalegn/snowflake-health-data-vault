-- Non-historised link: a clinical event is recorded once and never updated.
{{ automate_dv.nh_link(src_pk='CONDITION_HK', src_fk=['PATIENT_HK', 'ENCOUNTER_HK'],
                       src_payload=['CONDITION_ID', 'SNOMED_CODE', 'CONDITION', 'CLINICAL_STATUS', 'CATEGORY', 'ABATED_AT', 'RECORDED_AT'],
                       src_eff='ONSET_AT', src_ldts='LOAD_DATETIME',
                       src_source='RECORD_SOURCE', source_model='hstg_conditions') }}
