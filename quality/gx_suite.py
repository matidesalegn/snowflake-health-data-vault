"""Great Expectations suites for the marts, independent of where the data comes from.

The suites check what dbt tests do not express well: value distributions and plausible
clinical ranges (vital signs within physiological limits, encounter lengths, readmission
rate within a band), plus row-count floors. They run on pandas DataFrames, so the same code
runs in the unit tests on fixtures, on a laptop against Snowflake, or inside Snowflake in a
Snowpark procedure (scripts/sql/08_great_expectations.sql).
"""

from __future__ import annotations

import logging
import os
from dataclasses import dataclass

import great_expectations as gx
import pandas as pd

os.environ.setdefault("GX_ANALYTICS_ENABLED", "False")
logging.getLogger("great_expectations").setLevel(logging.ERROR)
E = gx.expectations

# LOINC code -> (min, max) for vital signs in the units Synthea uses.
VITAL_RANGES = {
    "8302-2": (30, 230),  # body height, cm
    "29463-7": (1, 300),  # body weight, kg
    "39156-5": (8, 80),  # BMI, kg/m2
    "8867-4": (20, 250),  # heart rate, /min
    "9279-1": (4, 60),  # respiratory rate, /min
    "8310-5": (30, 45),  # body temperature, Cel
    "72514-3": (0, 10),  # pain score
}


def patient_suite() -> gx.ExpectationSuite:
    s = gx.ExpectationSuite(name="dim_patient")
    s.add_expectation(E.ExpectTableRowCountToBeBetween(min_value=1000))
    s.add_expectation(E.ExpectColumnValuesToBeUnique(column="PATIENT_KEY"))
    s.add_expectation(E.ExpectColumnValuesToBeInSet(column="GENDER", value_set=["male", "female"]))
    s.add_expectation(E.ExpectColumnValuesToBeBetween(column="AGE_YEARS", min_value=0, max_value=125, mostly=1.0))
    s.add_expectation(E.ExpectColumnValuesToNotBeNull(column="BIRTH_DATE"))
    s.add_expectation(E.ExpectColumnValuesToMatchRegex(column="SSN", regex=r"^\d{3}-\d{2}-\d{4}$", mostly=0.95))
    # Synthea's population is Massachusetts; a different state would mean a parsing bug.
    s.add_expectation(E.ExpectColumnValuesToBeInSet(column="STATE", value_set=["Massachusetts", "MA"]))
    s.add_expectation(E.ExpectColumnProportionOfUniqueValuesToBeBetween(column="FAMILY_NAME", min_value=0.3))
    return s


def encounter_suite() -> gx.ExpectationSuite:
    s = gx.ExpectationSuite(name="fct_encounter")
    s.add_expectation(E.ExpectTableRowCountToBeBetween(min_value=50_000))
    s.add_expectation(E.ExpectColumnValuesToBeUnique(column="ENCOUNTER_KEY"))
    s.add_expectation(E.ExpectColumnValuesToNotBeNull(column="PATIENT_KEY"))
    s.add_expectation(E.ExpectColumnValuesToBeBetween(column="DURATION_MINUTES", min_value=0, max_value=60 * 24 * 365))
    s.add_expectation(
        E.ExpectColumnValuesToBeInSet(column="ENCOUNTER_CLASS", value_set=["AMB", "EMER", "IMP", "HH", "VR"])
    )
    # Ambulatory care dominates in any real or synthetic population.
    s.add_expectation(E.ExpectColumnMostCommonValueToBeInSet(column="ENCOUNTER_CLASS", value_set=["AMB"]))
    return s


def readmission_suite() -> gx.ExpectationSuite:
    s = gx.ExpectationSuite(name="bv_encounter_readmissions")
    s.add_expectation(E.ExpectColumnValuesToBeUnique(column="ENCOUNTER_HK"))
    s.add_expectation(E.ExpectColumnValuesToBeInSet(column="IS_READMITTED_30D", value_set=[True, False]))
    # Share of stays followed by a readmission: US all-cause rates sit near 14%; Synthea's
    # chronic-disease modules push it higher. Outside 2% to 40% means the rule broke.
    s.add_expectation(E.ExpectColumnMeanToBeBetween(column="IS_READMITTED_30D", min_value=0.02, max_value=0.40))
    return s


def vitals_suite() -> gx.ExpectationSuite:
    s = gx.ExpectationSuite(name="fct_observation_vitals")
    s.add_expectation(E.ExpectColumnValuesToNotBeNull(column="VALUE_NUMERIC"))
    for code, (lo, hi) in VITAL_RANGES.items():
        s.add_expectation(
            E.ExpectColumnValuesToBeBetween(
                column="VALUE_NUMERIC",
                min_value=lo,
                max_value=hi,
                mostly=0.999,
                row_condition=f'LOINC_CODE=="{code}"',
                condition_parser="pandas",
                meta={"loinc": code},
            )
        )
    return s


SUITES = {
    "dim_patient": patient_suite,
    "fct_encounter": encounter_suite,
    "bv_encounter_readmissions": readmission_suite,
    "fct_observation_vitals": vitals_suite,
}


@dataclass
class Result:
    suite: str
    success: bool
    evaluated: int
    failed: int
    failures: list[str]


def validate(name: str, df: pd.DataFrame) -> Result:
    """Run one suite on a DataFrame with upper-case Snowflake column names."""
    ctx = gx.get_context(mode="ephemeral")
    asset = ctx.data_sources.add_pandas(f"src_{name}").add_dataframe_asset(name)
    batch = asset.add_batch_definition_whole_dataframe("all")
    suite = ctx.suites.add(SUITES[name]())
    vd = ctx.validation_definitions.add(gx.ValidationDefinition(name=f"v_{name}", data=batch, suite=suite))
    res = vd.run(batch_parameters={"dataframe": df}, result_format="SUMMARY")
    failures = []
    for r in res.results:
        if not r.success:
            cfg = r.expectation_config
            col = cfg.kwargs.get("column", "")
            extra = cfg.meta.get("loinc", "") if cfg.meta else ""
            failures.append(f"{cfg.type}({col}{' ' + extra if extra else ''})")
    stats = res.statistics
    return Result(
        name, bool(res.success), stats["evaluated_expectations"], stats["unsuccessful_expectations"], failures
    )
