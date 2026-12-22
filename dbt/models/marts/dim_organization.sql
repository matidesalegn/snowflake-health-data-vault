select
    to_varchar(h.organization_hk, 'HEX')                     as organization_key,
    h.organization_id,
    s.organization_name,
    s.organization_type,
    s.city,
    s.state,
    s.postal_code
from {{ ref('hub_organization') }} as h
join {{ ref('sat_organization') }} as s on s.organization_hk = h.organization_hk
qualify row_number() over (partition by h.organization_hk order by s.load_datetime desc) = 1
