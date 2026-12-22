-- Non-historised link: a clinical event is recorded once and never updated.
{{ automate_dv.nh_link(src_pk='PROCEDURE_HK', src_fk=['PATIENT_HK', 'ENCOUNTER_HK'],
                       src_payload=['PROCEDURE_ID', 'SNOMED_CODE', 'PROCEDURE_NAME', 'PROCEDURE_STATUS', 'PERFORMED_END_AT'],
                       src_eff='PERFORMED_AT', src_ldts='LOAD_DATETIME',
                       src_source='RECORD_SOURCE', source_model='hstg_procedures') }}
