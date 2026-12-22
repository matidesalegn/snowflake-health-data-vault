-- Who, where and with whom: one row per distinct encounter / patient / practitioner /
-- organization combination.
{{ automate_dv.link(src_pk='ENCOUNTER_LINK_HK',
                    src_fk=['ENCOUNTER_HK', 'PATIENT_HK', 'PRACTITIONER_HK', 'ORGANIZATION_HK'],
                    src_ldts='LOAD_DATETIME', src_source='RECORD_SOURCE',
                    source_model='hstg_encounters') }}
