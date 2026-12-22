"""Build a demographic change batch for existing Synthea patients.

Synthea generates a population once; it does not produce "the same patients, a month later".
To exercise satellites and SCD2 snapshots we need exactly that, so this module takes patients
from an earlier batch and writes new versions of some of their Patient resources: people who
moved house, changed marital status, changed phone number, or died. Every change is
deterministic for a given seed, and a manifest records what changed so the warehouse can be
checked against it.
"""

from __future__ import annotations

import copy
import json
import random
from collections import Counter
from collections.abc import Iterable
from dataclasses import dataclass, field
from pathlib import Path

MARITAL = {
    "S": "Never Married",
    "M": "Married",
    "D": "Divorced",
    "W": "Widowed",
}
MARITAL_SYSTEM = "http://terminology.hl7.org/CodeSystem/v3-MaritalStatus"


@dataclass
class ChangePlan:
    moves: int = 60
    marital: int = 40
    phone: int = 30
    deaths: int = 8
    seed: int = 20261222


@dataclass
class ChangeResult:
    patients: list[dict]
    changes: Counter = field(default_factory=Counter)
    changed_ids: dict[str, list[str]] = field(default_factory=dict)


def read_ndjson(path: Path) -> list[dict]:
    with path.open() as fh:
        return [json.loads(line) for line in fh if line.strip()]


def is_alive(patient: dict) -> bool:
    return "deceasedDateTime" not in patient and not patient.get("deceasedBoolean", False)


def _marital_code(patient: dict) -> str | None:
    coding = (patient.get("maritalStatus") or {}).get("coding") or [{}]
    return coding[0].get("code")


def _set_marital(patient: dict, code: str) -> None:
    patient["maritalStatus"] = {
        "coding": [{"system": MARITAL_SYSTEM, "code": code, "display": MARITAL[code]}],
        "text": MARITAL[code],
    }


def _next_marital(current: str | None) -> str:
    # Plausible transitions only: single people marry, married people divorce or are widowed,
    # divorced and widowed people remarry.
    return {"S": "M", "M": "D", "D": "M", "W": "M"}.get(current or "S", "M")


def _new_phone(rng: random.Random) -> str:
    return f"555-{rng.randint(100, 999)}-{rng.randint(1000, 9999)}"


def build_change_batch(
    patients: Iterable[dict],
    changed_at: str,
    plan: ChangePlan | None = None,
) -> ChangeResult:
    """Return new versions of some patients, with `meta.lastUpdated` set to `changed_at`.

    Only living patients change. A patient can be picked by more than one kind of change
    (for example, moves and changes phone), which is what happens in real registries too.
    """
    plan = plan or ChangePlan()
    rng = random.Random(plan.seed)
    alive = sorted((p for p in patients if is_alive(p)), key=lambda p: p["id"])
    if not alive:
        raise ValueError("no living patients to change")
    donors = [p["address"][0] for p in alive if p.get("address")]

    def pick(n: int) -> list[dict]:
        return rng.sample(alive, min(n, len(alive)))

    by_id: dict[str, dict] = {}
    changed_ids: dict[str, list[str]] = {"move": [], "marital": [], "phone": [], "death": []}

    def version(p: dict) -> dict:
        if p["id"] not in by_id:
            by_id[p["id"]] = copy.deepcopy(p)
        return by_id[p["id"]]

    for p in pick(plan.moves):
        v = version(p)
        current = v["address"][0] if v.get("address") else None
        new_addr = copy.deepcopy(rng.choice(donors))
        # Make sure the move is a real change of address.
        while current is not None and new_addr.get("line") == current.get("line"):
            new_addr = copy.deepcopy(rng.choice(donors))
        v["address"] = [new_addr]
        changed_ids["move"].append(p["id"])

    for p in pick(plan.marital):
        v = version(p)
        _set_marital(v, _next_marital(_marital_code(v)))
        changed_ids["marital"].append(p["id"])

    for p in pick(plan.phone):
        v = version(p)
        old = (v.get("telecom") or [{}])[0].get("value")
        new = _new_phone(rng)
        while new == old:
            new = _new_phone(rng)
        v["telecom"] = [{"system": "phone", "value": new, "use": "home"}]
        changed_ids["phone"].append(p["id"])

    for p in pick(plan.deaths):
        v = version(p)
        v["deceasedDateTime"] = changed_at
        changed_ids["death"].append(p["id"])

    out = []
    for v in sorted(by_id.values(), key=lambda p: p["id"]):
        v.setdefault("meta", {})["lastUpdated"] = changed_at
        out.append(v)

    counts = Counter({k: len(v) for k, v in changed_ids.items()})
    counts["patients_changed"] = len(out)
    return ChangeResult(patients=out, changes=counts, changed_ids=changed_ids)


def write_change_batch(src_patient_file: Path, out_file: Path, changed_at: str, plan: ChangePlan | None = None) -> dict:
    result = build_change_batch(read_ndjson(src_patient_file), changed_at, plan)
    out_file.parent.mkdir(parents=True, exist_ok=True)
    with out_file.open("w") as fh:
        for p in result.patients:
            fh.write(json.dumps(p, separators=(",", ":")) + "\n")
    return {"changed_at": changed_at, **dict(result.changes)}
