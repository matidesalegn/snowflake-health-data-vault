with days as (
    {{ dbt_utils.date_spine(datepart='day',
                            start_date="'" ~ var('calendar_start') ~ "'::date",
                            end_date="'" ~ var('calendar_end') ~ "'::date") }}
)
select
    to_number(to_char(date_day, 'YYYYMMDD'))  as date_key,
    date_day::date                            as calendar_date,
    year(date_day)                            as year,
    quarter(date_day)                         as quarter,
    month(date_day)                           as month,
    monthname(date_day)                       as month_name,
    dayofweekiso(date_day)                    as iso_day_of_week,
    dayname(date_day)                         as day_name,
    dayofweekiso(date_day) in (6, 7)          as is_weekend
from days
