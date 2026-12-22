from health_vault.changes import ChangePlan, build_change_batch, is_alive

CHANGED_AT = "2026-12-15T09:00:00+00:00"


def test_counts_and_only_living_patients(patients):
    res = build_change_batch(patients, CHANGED_AT, ChangePlan(moves=20, marital=15, phone=10, deaths=3, seed=7))
    assert res.changes["move"] == 20 and res.changes["marital"] == 15
    assert res.changes["phone"] == 10 and res.changes["death"] == 3
    before = {p["id"]: p for p in patients}
    assert all(is_alive(before[p["id"]]) for p in res.patients)
    assert res.changes["patients_changed"] == len(res.patients) == len({p["id"] for p in res.patients})


def test_every_output_differs_and_is_stamped(patients):
    res = build_change_batch(patients, CHANGED_AT)
    before = {p["id"]: p for p in patients}
    for p in res.patients:
        assert p["meta"]["lastUpdated"] == CHANGED_AT
        old = {k: v for k, v in before[p["id"]].items() if k != "meta"}
        new = {k: v for k, v in p.items() if k != "meta"}
        assert old != new


def test_input_not_mutated(patients):
    snapshot = [dict(p) for p in patients]
    build_change_batch(patients, CHANGED_AT)
    assert [p.get("meta") for p in patients] == [p.get("meta") for p in snapshot]
    assert all("lastUpdated" not in (p.get("meta") or {}) for p in patients)


def test_deterministic(patients):
    a = build_change_batch(patients, CHANGED_AT, ChangePlan(seed=1))
    b = build_change_batch(patients, CHANGED_AT, ChangePlan(seed=1))
    assert a.patients == b.patients


def test_transitions_are_plausible(patients):
    res = build_change_batch(patients, CHANGED_AT, ChangePlan(moves=0, phone=0, deaths=0, marital=50))
    before = {p["id"]: p["maritalStatus"]["coding"][0]["code"] for p in patients}
    for p in res.patients:
        assert (before[p["id"]], p["maritalStatus"]["coding"][0]["code"]) in {
            ("M", "D"),
            ("S", "M"),
            ("D", "M"),
            ("W", "M"),
        }
