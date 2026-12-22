import hashlib
import json
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]


def make_patient(pid: str, *, alive: bool = True, marital: str = "M", phone: str = "555-111-2222") -> dict:
    p = {
        "resourceType": "Patient",
        "id": pid,
        "name": [{"family": f"Fam{pid}", "given": [f"Giv{pid}"]}],
        "telecom": [{"system": "phone", "value": phone, "use": "home"}],
        "gender": "female",
        "birthDate": "1980-05-01",
        "maritalStatus": {"coding": [{"code": marital}]},
        "address": [{"line": [f"{pid} Main St"], "city": "Boston", "state": "MA", "postalCode": "02101"}],
    }
    if not alive:
        p["deceasedDateTime"] = "2020-01-01T00:00:00+00:00"
    return p


@pytest.fixture
def patients() -> list[dict]:
    return [make_patient(f"p{i:03d}", alive=i % 10 != 0) for i in range(200)]


@pytest.fixture
def batch_dir(tmp_path: Path, patients: list[dict]) -> Path:
    d = tmp_path / "fhir"
    d.mkdir()
    (d / "Patient.ndjson").write_text("".join(json.dumps(p) + "\n" for p in patients))
    obs = [
        {
            "resourceType": "Observation",
            "id": f"o{i}",
            "subject": {"reference": f"Patient/p{i % 200:03d}"},
            "valueQuantity": {"value": i % 97},
            "note": hashlib.sha256(str(i).encode()).hexdigest(),
        }
        for i in range(20_000)
    ]
    (d / "Observation.ndjson").write_text("".join(json.dumps(o) + "\n" for o in obs))
    return d
