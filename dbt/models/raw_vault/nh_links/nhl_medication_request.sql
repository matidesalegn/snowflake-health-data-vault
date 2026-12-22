-- Non-historised link: a clinical event is recorded once and never updated.
{{ automate_dv.nh_link(src_pk='MEDICATION_REQUEST_HK', src_fk=['PATIENT_HK', 'ENCOUNTER_HK'],
                       src_payload=['MEDICATION_REQUEST_ID', 'PRACTITIONER_ID', 'RXNORM_CODE', 'MEDICATION', 'REQUEST_STATUS', 'INTENT'],
                       src_eff='AUTHORED_AT', src_ldts='LOAD_DATETIME',
                       src_source='RECORD_SOURCE', source_model='hstg_medication_requests') }}
