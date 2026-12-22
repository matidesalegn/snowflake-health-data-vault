"""The Snowpark business rule, run on Snowpark's local emulator (no account needed)."""

import datetime as dt
import importlib.util

import pytest

from tests.conftest import ROOT

snowpark = pytest.importorskip("snowflake.snowpark")

spec = importlib.util.spec_from_file_location(
    "bv_readmissions", ROOT / "dbt/models/business_vault/bv_encounter_readmissions.py"
)
bv = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bv)


@pytest.fixture(scope="module")
def session():
    s = snowpark.Session.builder.config("local_testing", True).create()
    yield s
    s.close()


def day(d: int) -> dt.datetime:
    return dt.datetime(2026, 1, 1) + dt.timedelta(days=d - 1)


COLS = ["PATIENT_HK", "ENCOUNTER_HK", "ENCOUNTER_CLASS", "STARTED_AT", "ENDED_AT"]


def run(session, rows):
    # The local emulator mis-aligns rows when a filter feeds a window function in one plan, so
    # the class filter is tested on its own and the window rule gets inpatient rows here.
    stays = bv.inpatient_stays(session.create_dataframe(rows, schema=COLS)).collect()
    df = session.create_dataframe(
        [tuple(r) for r in stays], schema=["PATIENT_HK", "ENCOUNTER_HK", "STARTED_AT", "ENDED_AT"]
    )
    return {r["ENCOUNTER_HK"]: r for r in bv.flag_readmissions(df, 30).collect()}


def test_readmission_within_window(session):
    out = run(session, [("p1", "a", "IMP", day(1), day(3)), ("p1", "b", "IMP", day(20), day(22))])
    assert out["a"]["NEXT_ENCOUNTER_HK"] == "b"
    assert out["a"]["DAYS_TO_READMISSION"] == 17
    assert out["a"]["IS_READMITTED_30D"] is True
    assert out["b"]["IS_READMITTED_30D"] is False and out["b"]["DAYS_TO_READMISSION"] is None


def test_outside_window_and_other_classes_ignored(session):
    out = run(
        session,
        [
            ("p1", "a", "IMP", day(1), day(3)),
            ("p1", "x", "AMB", day(10), day(10)),  # ambulatory visit is not an admission
            ("p1", "b", "IMP", day(40), day(41)),  # 37 days after discharge
        ],
    )
    assert set(out) == {"a", "b"}
    assert out["a"]["NEXT_ENCOUNTER_HK"] == "b"
    assert out["a"]["IS_READMITTED_30D"] is False


def test_boundary_and_overlap(session):
    out = run(
        session,
        [
            ("p1", "a", "IMP", day(1), day(5)),
            ("p1", "b", "IMP", day(3), day(6)),  # starts before a ends: overlap, not readmission
            ("p1", "c", "IMP", day(36), day(37)),  # exactly 30 days after b's discharge
        ],
    )
    assert out["a"]["OVERLAPS_NEXT_STAY"] is True and out["a"]["IS_READMITTED_30D"] is False
    assert out["b"]["DAYS_TO_READMISSION"] == 30 and out["b"]["IS_READMITTED_30D"] is True


def test_patients_do_not_mix(session):
    out = run(session, [("p1", "a", "IMP", day(1), day(2)), ("p2", "b", "IMP", day(5), day(6))])
    assert out["a"]["NEXT_ENCOUNTER_HK"] is None and out["b"]["NEXT_ENCOUNTER_HK"] is None
