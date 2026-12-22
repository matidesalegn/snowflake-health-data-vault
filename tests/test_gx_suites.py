"""Each Great Expectations suite passes on plausible data and catches a planted problem."""

import pandas as pd
import pytest

pytest.importorskip("great_expectations")
from quality.gx_suite import validate  # noqa: E402


def patients(n=1200):
    return pd.DataFrame(
        {
            "PATIENT_KEY": [f"k{i}" for i in range(n)],
            "GENDER": ["male", "female"] * (n // 2),
            "AGE_YEARS": [i % 100 for i in range(n)],
            "BIRTH_DATE": pd.to_datetime("1980-01-01"),
            "SSN": [f"999-{i % 100:02d}-{i % 10000:04d}" for i in range(n)],
            "STATE": "Massachusetts",
            "FAMILY_NAME": [f"F{i}" for i in range(n)],
        }
    )


def test_patient_suite_passes_and_catches_bad_state():
    assert validate("dim_patient", patients()).success
    bad = patients()
    bad.loc[0, "STATE"] = "Texas"
    res = validate("dim_patient", bad)
    assert not res.success and any("STATE" in f for f in res.failures)


def test_vitals_ranges_apply_per_loinc_code():
    ok = pd.DataFrame({"LOINC_CODE": ["8302-2", "8867-4"] * 1000, "VALUE_NUMERIC": [170.0, 72.0] * 1000})
    assert validate("fct_observation_vitals", ok).success
    bad = ok.copy()
    bad.loc[bad.LOINC_CODE == "8867-4", "VALUE_NUMERIC"] = 900.0  # heart rate 900/min
    res = validate("fct_observation_vitals", bad)
    assert not res.success and any("8867-4" in f for f in res.failures)


def test_readmission_rate_band():
    df = pd.DataFrame({"ENCOUNTER_HK": range(100), "IS_READMITTED_30D": [True] * 15 + [False] * 85})
    assert validate("bv_encounter_readmissions", df).success
    df["IS_READMITTED_30D"] = True
    assert not validate("bv_encounter_readmissions", df).success
