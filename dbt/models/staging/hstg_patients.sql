{{ config(materialized='view') }}
{%- set yaml_metadata -%}
source_model: stg_fhir__patients
derived_columns:
  RECORD_SOURCE: "!synthea.fhir.Patient"
hashed_columns:
  PATIENT_HK: PATIENT_ID
  PATIENT_PII_HASHDIFF:
    is_hashdiff: true
    columns: [MRN, SSN, DRIVERS_LICENSE, PASSPORT, NAME_PREFIX, GIVEN_NAME, FAMILY_NAME, BIRTH_DATE,
              PHONE, ADDRESS_LINE, CITY, POSTAL_CODE, LATITUDE, LONGITUDE]
  PATIENT_DEMOGRAPHICS_HASHDIFF:
    is_hashdiff: true
    columns: [GENDER, BIRTH_SEX, RACE, ETHNICITY, MARITAL_STATUS_CODE, MARITAL_STATUS, LANGUAGE,
              STATE, COUNTRY, DECEASED_AT]
{%- endset -%}
{% set m = fromyaml(yaml_metadata) %}
{{ automate_dv.stage(include_source_columns=true, source_model=m['source_model'],
                     derived_columns=m['derived_columns'], hashed_columns=m['hashed_columns']) }}
