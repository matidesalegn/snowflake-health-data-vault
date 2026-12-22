select
    resource_id                                        as organization_id,
    resource:name::string                              as organization_name,
    {{ fhir_code('resource:type[0]') }}                as organization_type,
    filter(resource:telecom, t -> t:system::string = 'phone')[0]:value::string as phone,
    resource:address[0]:line[0]::string                as address_line,
    resource:address[0]:city::string                   as city,
    resource:address[0]:state::string                  as state,
    resource:address[0]:postalCode::string             as postal_code,
    batch_id,
    load_datetime,
    effective_from
from {{ ref('base_fhir_resources') }}
where resource_type = 'Organization'
