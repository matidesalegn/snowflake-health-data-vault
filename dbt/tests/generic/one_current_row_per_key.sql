{% test one_current_row_per_key(model, key) %}
-- SCD2: every key has exactly one open version.
select {{ key }}, count_if(valid_to is null) as open_versions
from {{ model }}
group by {{ key }}
having count_if(valid_to is null) <> 1
{% endtest %}
