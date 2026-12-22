"""Business vault rule, written with Snowpark: 30-day inpatient readmissions.

For each inpatient stay (encounter class IMP), find the patient's next inpatient admission.
The stay counts as followed by a readmission when the next admission starts within
`readmission_window_days` of this stay's discharge. This is a simplified version of the CMS
all-cause measure: no planned-admission exclusions and no transfer logic. Synthea sometimes
starts the next inpatient stay before the previous one ends; such overlapping stays are
flagged and do not count as readmissions.
"""

import snowflake.snowpark.functions as F
from snowflake.snowpark import DataFrame, Window

INPATIENT = "IMP"


def inpatient_stays(encounters: DataFrame) -> DataFrame:
    """encounters needs PATIENT_HK, ENCOUNTER_HK, ENCOUNTER_CLASS, STARTED_AT, ENDED_AT."""
    return encounters.filter(F.col("ENCOUNTER_CLASS") == INPATIENT).select(
        "PATIENT_HK", "ENCOUNTER_HK", "STARTED_AT", "ENDED_AT"
    )


def flag_readmissions(stays: DataFrame, window_days: int) -> DataFrame:
    """stays: inpatient stays only (see inpatient_stays)."""
    by_patient = Window.partition_by("PATIENT_HK").order_by(F.col("STARTED_AT"))  # ties: see tests/singular
    stays = stays.with_column("NEXT_ENCOUNTER_HK", F.lead("ENCOUNTER_HK").over(by_patient)).with_column(
        "NEXT_ADMITTED_AT", F.lead("STARTED_AT").over(by_patient)
    )
    stays = stays.with_column("DAYS_TO_READMISSION", F.datediff("day", F.col("ENDED_AT"), F.col("NEXT_ADMITTED_AT")))
    days = F.col("DAYS_TO_READMISSION")
    stays = stays.with_column("OVERLAPS_NEXT_STAY", F.coalesce(days < F.lit(0), F.lit(False)))
    stays = stays.with_column(
        "IS_READMITTED_30D", F.coalesce((days >= F.lit(0)) & (days <= F.lit(window_days)), F.lit(False))
    )
    return stays.select(
        "ENCOUNTER_HK",
        "PATIENT_HK",
        "STARTED_AT",
        "ENDED_AT",
        "NEXT_ENCOUNTER_HK",
        "NEXT_ADMITTED_AT",
        "DAYS_TO_READMISSION",
        "OVERLAPS_NEXT_STAY",
        "IS_READMITTED_30D",
    )


def model(dbt, session):
    dbt.config(materialized="table", packages=["snowflake-snowpark-python"])
    window_days = int(dbt.config.get("readmission_window_days") or 30)
    encounters = dbt.ref("int_encounter_current")
    return flag_readmissions(inpatient_stays(encounters), window_days)
