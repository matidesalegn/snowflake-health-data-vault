"""Snowpark handler that runs the Great Expectations suites inside Snowflake.

scripts/sql/08_great_expectations.sql unpacks this file and gx_suite.py onto a stage and
creates OPS.RUN_GX_SUITES with them as imports, so the suites run next to the data with
the great-expectations package from Snowflake's Anaconda channel. Results are appended
to OPS.GX_RESULTS (one row per suite per run) and returned as a summary string.
"""

from __future__ import annotations

import json
from datetime import UTC, datetime

from gx_suite import VITAL_RANGES, validate

# The LOINC codes are constants from gx_suite.py, not input, so building this IN list is safe.
_VITAL_CODES = ", ".join(f"'{c}'" for c in VITAL_RANGES)

# Suite name -> query that produces its DataFrame (upper-case column names, as Snowflake returns them).
QUERIES = {
    "dim_patient": "select * from HEALTH_VAULT.MARTS.DIM_PATIENT",
    "fct_encounter": "select * from HEALTH_VAULT.MARTS.FCT_ENCOUNTER",
    "bv_encounter_readmissions": "select * from HEALTH_VAULT.BUSINESS_VAULT.BV_ENCOUNTER_READMISSIONS",
    "fct_observation_vitals": "select LOINC_CODE, VALUE_NUMERIC from HEALTH_VAULT.MARTS.FCT_OBSERVATION "  # noqa: S608
    f"where LOINC_CODE in ({_VITAL_CODES})",
}


def main(session) -> str:
    run_at = datetime.now(UTC).replace(tzinfo=None)
    rows, summary = [], []
    for name, sql in QUERIES.items():
        df = session.sql(sql).to_pandas()
        res = validate(name, df)
        rows.append((run_at, res.suite, res.success, len(df), res.evaluated, res.failed, json.dumps(res.failures)))
        summary.append(f"{res.suite}: {'PASS' if res.success else 'FAIL'} {res.evaluated - res.failed}/{res.evaluated}"
                       + (f" failed={res.failures}" if res.failures else ""))
    session.create_dataframe(
        rows, schema=["RUN_AT", "SUITE", "SUCCESS", "ROWS_CHECKED", "EVALUATED", "FAILED", "FAILURES"]
    ).write.mode("append").save_as_table("HEALTH_VAULT.OPS.GX_RESULTS")
    return " | ".join(summary)
