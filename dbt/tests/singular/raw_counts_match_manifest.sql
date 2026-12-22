-- Every batch that has been loaded, loaded completely: rows per batch and resource type in
-- RAW equal the counts prepare_batches.py wrote into the manifest when it built the files.
-- Reconciled per batch, not per file, because Snowsight's upload dialog can store files under
-- generated names. Batches still waiting in the manifest (not loaded yet) are not checked.
with loaded as (
    select distinct batch_id from {{ source('raw', 'fhir_resources') }}
),
expected as (
    select m.batch_id, m.resource_type, sum(m.expected_rows) as expected_rows
    from {{ ref('load_manifest') }} as m
    inner join loaded using (batch_id)
    group by all
),
actual as (
    select batch_id, resource_type, count(*) as actual_rows
    from {{ source('raw', 'fhir_resources') }}
    group by all
)
select coalesce(e.batch_id, a.batch_id) as batch_id,
       coalesce(e.resource_type, a.resource_type) as resource_type,
       e.expected_rows, a.actual_rows
from expected as e
full outer join actual as a using (batch_id, resource_type)
where e.expected_rows is distinct from a.actual_rows
