select
    to_varchar(h.practitioner_hk, 'HEX')                     as practitioner_key,
    h.practitioner_id,
    s.npi,
    trim(concat_ws(' ', s.name_prefix, s.given_name, s.family_name)) as practitioner_name,
    s.gender,
    s.city,
    s.state
from {{ ref('hub_practitioner') }} as h
join {{ ref('sat_practitioner') }} as s on s.practitioner_hk = h.practitioner_hk
qualify row_number() over (partition by h.practitioner_hk order by s.load_datetime desc) = 1
