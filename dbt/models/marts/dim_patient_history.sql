{{ config(materialized='masked_table') }}
-- SCD type 2 patient dimension from the dbt snapshot: one row per version of a patient,
-- valid_from = the source's effective date, valid_to null for the current version.
select
    patient_key,
    dbt_scd_id                                     as patient_version_key,
    marital_status,
    address_line,
    city,
    postal_code,
    state,
    phone,
    is_deceased,
    deceased_at::date                              as deceased_date,
    dbt_valid_from                                 as valid_from,
    dbt_valid_to                                   as valid_to,
    dbt_valid_to is null                           as is_current
from {{ ref('snap_patient') }}
