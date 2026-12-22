{% snapshot snap_patient %}
{{ config(
    unique_key='patient_key',
    strategy='timestamp',
    updated_at='effective_from',
    invalidate_hard_deletes=false
) }}
select
    patient_key, marital_status, address_line, city, postal_code, state, phone,
    is_deceased, deceased_at, effective_from
from {{ ref('int_patient_current') }}
{% endsnapshot %}
