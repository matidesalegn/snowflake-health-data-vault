"""Turn Synthea output into the files that go to the Snowflake stage.

  b001 = Synthea population 1 (all modelled resource types)
  b002 = Synthea population 2 (new patients) + new versions of some b001 patients
         (moves, marital status, phone, deaths) from health_vault.changes

Writes data/stage/batch=<id>/fhir_<id>_partNN.ndjson.gz and dbt/seeds/load_manifest.csv.
Usage: python scripts/prepare_batches.py [--synthea data/synthea] [--out data/stage]
"""

from __future__ import annotations

import argparse
import itertools
import json
from pathlib import Path

from health_vault import RESOURCE_TYPES
from health_vault.changes import ChangePlan, write_change_batch
from health_vault.packaging import iter_resources, package_batch, write_manifest

ROOT = Path(__file__).resolve().parents[1]
B002_CHANGED_AT = "2026-12-15T09:00:00+00:00"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--synthea", type=Path, default=ROOT / "data/synthea")
    ap.add_argument("--out", type=Path, default=ROOT / "data/stage")
    ap.add_argument("--manifest", type=Path, default=ROOT / "dbt/seeds/load_manifest.csv")
    args = ap.parse_args()

    if args.manifest.exists():
        args.manifest.unlink()

    # b001
    parts = package_batch("b001", iter_resources(args.synthea / "b001/fhir"), args.out / "batch=b001")
    write_manifest("b001", parts, args.manifest)
    print("b001:", [(p.name, p.rows, p.size) for p in parts])

    # b002: changes first, then the new population
    changes_file = args.synthea / "b002_changes/Patient.ndjson"
    summary = write_change_batch(args.synthea / "b001/fhir/Patient.ndjson", changes_file, B002_CHANGED_AT, ChangePlan())
    (args.out / "b002_changes.json").parent.mkdir(parents=True, exist_ok=True)
    (args.out / "b002_changes.json").write_text(json.dumps(summary, indent=2))
    resources = itertools.chain(
        iter_resources(changes_file.parent, ["Patient"]),
        iter_resources(args.synthea / "b002/fhir", RESOURCE_TYPES),
    )
    parts = package_batch("b002", resources, args.out / "batch=b002")
    write_manifest("b002", parts, args.manifest)
    print("b002:", [(p.name, p.rows, p.size) for p in parts])
    print("changes:", summary)


if __name__ == "__main__":
    main()
