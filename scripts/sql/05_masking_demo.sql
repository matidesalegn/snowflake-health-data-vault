-- The same three patients, as an analyst and as a clinician. No grants differ between the two
-- roles; the PHI tag's masking policies decide what each one sees.
USE WAREHOUSE HV_ANALYTICS_WH;

USE ROLE HV_ANALYST;
SELECT patient_id, given_name, family_name, birth_date, ssn, phone, address_line, postal_code,
       latitude, longitude, gender, age_years, state
FROM HEALTH_VAULT.MARTS.DIM_PATIENT ORDER BY patient_key LIMIT 3;

USE ROLE HV_CLINICIAN;
SELECT patient_id, given_name, family_name, birth_date, ssn, phone, address_line, postal_code,
       latitude, longitude, gender, age_years, state
FROM HEALTH_VAULT.MARTS.DIM_PATIENT ORDER BY patient_key LIMIT 3;

-- Analysts cannot read the raw vault or raw FHIR at all (no grant): this fails for HV_ANALYST.
-- Snowsight sessions start with USE SECONDARY ROLES ALL, so a user who also holds ACCOUNTADMIN
-- would get through on a secondary role. Turn them off to test the role on its own. (The masking
-- policies use CURRENT_ROLE(), so secondary roles never unmask data.)
USE ROLE HV_ANALYST;
USE SECONDARY ROLES NONE;
SELECT COUNT(*) FROM HEALTH_VAULT.RAW_VAULT.SAT_PATIENT_PII;
