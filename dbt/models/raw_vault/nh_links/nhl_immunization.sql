-- Non-historised link: a clinical event is recorded once and never updated.
{{ automate_dv.nh_link(src_pk='IMMUNIZATION_HK', src_fk=['PATIENT_HK', 'ENCOUNTER_HK'],
                       src_payload=['IMMUNIZATION_ID', 'CVX_CODE', 'VACCINE', 'IMMUNIZATION_STATUS'],
                       src_eff='OCCURRED_AT', src_ldts='LOAD_DATETIME',
                       src_source='RECORD_SOURCE', source_model='hstg_immunizations') }}
