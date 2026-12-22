-- Row counts per layer, satellite versions per batch, SCD2 versions, readmissions,
-- dynamic table state and test results of the last run.
USE ROLE HV_TRANSFORMER;
USE WAREHOUSE HV_TRANSFORM_WH;
USE DATABASE HEALTH_VAULT;

SELECT 'raw.fhir_resources' AS object, COUNT(*) AS row_count FROM RAW.FHIR_RESOURCES
UNION ALL SELECT 'hub_patient', COUNT(*) FROM RAW_VAULT.HUB_PATIENT
UNION ALL SELECT 'hub_encounter', COUNT(*) FROM RAW_VAULT.HUB_ENCOUNTER
UNION ALL SELECT 'hub_practitioner', COUNT(*) FROM RAW_VAULT.HUB_PRACTITIONER
UNION ALL SELECT 'hub_organization', COUNT(*) FROM RAW_VAULT.HUB_ORGANIZATION
UNION ALL SELECT 'link_encounter', COUNT(*) FROM RAW_VAULT.LINK_ENCOUNTER
UNION ALL SELECT 'sat_patient_pii', COUNT(*) FROM RAW_VAULT.SAT_PATIENT_PII
UNION ALL SELECT 'sat_patient_demographics', COUNT(*) FROM RAW_VAULT.SAT_PATIENT_DEMOGRAPHICS
UNION ALL SELECT 'sat_encounter_details', COUNT(*) FROM RAW_VAULT.SAT_ENCOUNTER_DETAILS
UNION ALL SELECT 'sat_organization', COUNT(*) FROM RAW_VAULT.SAT_ORGANIZATION
UNION ALL SELECT 'sat_practitioner', COUNT(*) FROM RAW_VAULT.SAT_PRACTITIONER
UNION ALL SELECT 'nhl_condition', COUNT(*) FROM RAW_VAULT.NHL_CONDITION
UNION ALL SELECT 'nhl_observation', COUNT(*) FROM RAW_VAULT.NHL_OBSERVATION
UNION ALL SELECT 'nhl_medication_request', COUNT(*) FROM RAW_VAULT.NHL_MEDICATION_REQUEST
UNION ALL SELECT 'nhl_procedure', COUNT(*) FROM RAW_VAULT.NHL_PROCEDURE
UNION ALL SELECT 'nhl_immunization', COUNT(*) FROM RAW_VAULT.NHL_IMMUNIZATION
UNION ALL SELECT 'bv_encounter_readmissions', COUNT(*) FROM BUSINESS_VAULT.BV_ENCOUNTER_READMISSIONS
UNION ALL SELECT 'snap_patient', COUNT(*) FROM SNAPSHOTS.SNAP_PATIENT
UNION ALL SELECT 'dim_patient', COUNT(*) FROM MARTS.DIM_PATIENT
UNION ALL SELECT 'dim_patient_history', COUNT(*) FROM MARTS.DIM_PATIENT_HISTORY
UNION ALL SELECT 'fct_encounter', COUNT(*) FROM MARTS.FCT_ENCOUNTER
UNION ALL SELECT 'fct_observation', COUNT(*) FROM MARTS.FCT_OBSERVATION
UNION ALL SELECT 'fct_condition', COUNT(*) FROM MARTS.FCT_CONDITION
UNION ALL SELECT 'fct_medication_request', COUNT(*) FROM MARTS.FCT_MEDICATION_REQUEST
UNION ALL SELECT 'dt_encounters_daily', COUNT(*) FROM MARTS.DT_ENCOUNTERS_DAILY
ORDER BY 1;

-- Satellite rows by load (one load per batch build)
SELECT 'sat_patient_pii' AS sat, load_datetime, COUNT(*) AS rows_inserted
FROM RAW_VAULT.SAT_PATIENT_PII GROUP BY ALL
UNION ALL
SELECT 'sat_patient_demographics', load_datetime, COUNT(*) FROM RAW_VAULT.SAT_PATIENT_DEMOGRAPHICS GROUP BY ALL
ORDER BY 1, 2;

-- SCD2: how many patients have more than one version, and which attributes changed
SELECT COUNT(DISTINCT patient_key) AS patients_with_history
FROM MARTS.DIM_PATIENT_HISTORY WHERE NOT is_current;

-- Readmissions
SELECT COUNT(*) AS inpatient_stays,
       COUNT_IF(is_readmitted_30d) AS followed_by_readmission_30d,
       COUNT_IF(overlaps_next_stay) AS overlapping_stays,
       ROUND(100 * COUNT_IF(is_readmitted_30d) / COUNT(*), 1) AS readmission_rate_pct
FROM BUSINESS_VAULT.BV_ENCOUNTER_READMISSIONS;

-- Dynamic table
SHOW DYNAMIC TABLES IN SCHEMA MARTS;
SELECT name, state, refresh_action, refresh_trigger, data_timestamp,
       DATEDIFF('second', refresh_start_time, refresh_end_time) AS refresh_seconds
FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(NAME => 'HEALTH_VAULT.MARTS.DT_ENCOUNTERS_DAILY'))
ORDER BY refresh_start_time DESC LIMIT 5;
