select
    resource_id                                        as practitioner_id,
    filter(resource:identifier, i -> i:system::string = 'http://hl7.org/fhir/sid/us-npi')[0]:value::string as npi,
    resource:name[0]:prefix[0]::string                 as name_prefix,
    resource:name[0]:given[0]::string                  as given_name,
    resource:name[0]:family::string                    as family_name,
    resource:gender::string                            as gender,
    resource:address[0]:city::string                   as city,
    resource:address[0]:state::string                  as state,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'Practitioner'
