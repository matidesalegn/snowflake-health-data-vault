-- Cross-check the Snowpark business rule against the same rule written in SQL. Any
-- difference in the next stay, the day count or the flag fails the test. Also fails if a
-- patient has two inpatient stays starting at the same instant (the window would be ambiguous).
with stays as (
    select encounter_hk, patient_hk, started_at, ended_at,
           lead(encounter_hk) over (partition by patient_hk order by started_at) as next_hk,
           lead(started_at) over (partition by patient_hk order by started_at) as next_at,
           count(*) over (partition by patient_hk, started_at) as same_start
    from {{ ref('int_encounter_current') }}
    where encounter_class = 'IMP'
),
sql_rule as (
    select encounter_hk, next_hk, same_start,
           datediff('day', ended_at, next_at) as days,
           coalesce(days between 0 and {{ var('readmission_window_days') }}, false) as readmitted
    from stays
)
select s.encounter_hk, s.same_start, s.days, p.days_to_readmission, s.readmitted, p.is_readmitted_30d
from sql_rule as s
full outer join {{ ref('bv_encounter_readmissions') }} as p using (encounter_hk)
where s.same_start > 1
   or p.encounter_hk is null or s.encounter_hk is null
   or s.next_hk is distinct from p.next_encounter_hk
   or s.days is distinct from p.days_to_readmission
   or s.readmitted <> p.is_readmitted_30d
