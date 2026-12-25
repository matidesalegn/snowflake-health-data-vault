{{ config(materialized='masked_table') }}
-- Current patient dimension. PHI columns carry `meta.phi` in _marts.yml. They are tagged before
-- the rows are loaded, and the tag's masking policies decide what each role sees.
select
    patient_key,
    patient_id,
    mrn, ssn, drivers_license, passport,
    given_name, family_name, birth_date,
    year(birth_date)                                           as birth_year,
    case
        when is_deceased then null
        else datediff('year', birth_date, current_date())
           - iff(dateadd('year', datediff('year', birth_date, current_date()), birth_date) > current_date(), 1, 0)
    end                                                        as age_years,
    phone, address_line, city, postal_code, latitude, longitude,
    state, country,
    gender, birth_sex, race, ethnicity, marital_status, language,
    is_deceased,
    deceased_at::date                                          as deceased_date,
    effective_from                                             as current_since
from {{ ref('int_patient_current') }}
