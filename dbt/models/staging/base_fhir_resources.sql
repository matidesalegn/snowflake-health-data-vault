-- Every raw resource with its batch's extract time and a deduplication rank. Synthea writes
-- some Organization and Practitioner resources more than once per batch; the latest batch wins
-- across batches, and identical copies inside a batch collapse to one row.
select
    r.resource_type,
    r.resource_id,
    r.resource,
    r.batch_id,
    r.source_file,
    r.loaded_at::timestamp_ntz as load_datetime,
    coalesce(
        try_to_timestamp_ntz(r.resource:meta:lastUpdated::string),
        b.extracted_at
    ) as effective_from
from {{ source('raw', 'fhir_resources') }} as r
join {{ ref('batches') }} as b using (batch_id)
qualify row_number() over (
    partition by r.resource_type, r.resource_id, r.batch_id
    order by r.source_file, r.file_row_number
) = 1
