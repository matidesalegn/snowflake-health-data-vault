{% set race_url = 'http://hl7.org/fhir/us/core/StructureDefinition/us-core-race' %}
{% set eth_url = 'http://hl7.org/fhir/us/core/StructureDefinition/us-core-ethnicity' %}
{% set birthsex_url = 'http://hl7.org/fhir/us/core/StructureDefinition/us-core-birthsex' %}
{% set geo_url = 'http://hl7.org/fhir/StructureDefinition/geolocation' %}

with src as (
    select * from {{ ref('base_fhir_resources') }} where resource_type = 'Patient'
)

select
    resource_id                                                   as patient_id,
    {{ fhir_identifier('resource:identifier', 'MR') }}            as mrn,
    {{ fhir_identifier('resource:identifier', 'SS') }}            as ssn,
    {{ fhir_identifier('resource:identifier', 'DL') }}            as drivers_license,
    {{ fhir_identifier('resource:identifier', 'PPN') }}           as passport,
    resource:name[0]:prefix[0]::string                            as name_prefix,
    resource:name[0]:given[0]::string                             as given_name,
    resource:name[0]:family::string                               as family_name,
    resource:gender::string                                       as gender,
    {{ fhir_extension('resource:extension', birthsex_url) }}:valueCode::string as birth_sex,
    try_to_date(resource:birthDate::string)                       as birth_date,
    {{ fhir_ts('resource:deceasedDateTime') }}                    as deceased_at,
    {{ fhir_code('resource:maritalStatus') }}                     as marital_status_code,
    {{ fhir_display('resource:maritalStatus') }}                  as marital_status,
    {{ fhir_extension(fhir_extension('resource:extension', race_url) ~ ':extension', 'text') }}:valueString::string as race,
    {{ fhir_extension(fhir_extension('resource:extension', eth_url) ~ ':extension', 'text') }}:valueString::string as ethnicity,
    resource:communication[0]:language:coding[0]:code::string     as language,
    filter(resource:telecom, t -> t:system::string = 'phone')[0]:value::string as phone,
    resource:address[0]:line[0]::string                           as address_line,
    resource:address[0]:city::string                              as city,
    resource:address[0]:state::string                             as state,
    resource:address[0]:postalCode::string                        as postal_code,
    resource:address[0]:country::string                           as country,
    {{ fhir_extension(fhir_extension('resource:address[0]:extension', geo_url) ~ ':extension', 'latitude') }}:valueDecimal::float  as latitude,
    {{ fhir_extension(fhir_extension('resource:address[0]:extension', geo_url) ~ ':extension', 'longitude') }}:valueDecimal::float as longitude,
    batch_id,
    load_datetime,
    effective_from
from src
