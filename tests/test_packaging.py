import csv
import gzip
import json

from health_vault.packaging import iter_resources, package_batch, write_manifest


def test_parts_respect_size_and_keep_every_row(tmp_path, batch_dir):
    parts = package_batch("b001", iter_resources(batch_dir), tmp_path / "out", max_bytes=200_000)
    assert len(parts) > 1
    assert all(p.size <= 200_000 for p in parts)
    lines = [json.loads(line) for p in parts for line in gzip.open(p.path, "rt")]
    assert len(lines) == 200 + 20_000
    assert sum(p.rows for p in parts) == len(lines)
    assert {r["resourceType"] for r in lines} == {"Patient", "Observation"}


def test_output_is_byte_identical_between_runs(tmp_path, batch_dir):
    a = package_batch("b001", iter_resources(batch_dir), tmp_path / "a", max_bytes=200_000)
    b = package_batch("b001", iter_resources(batch_dir), tmp_path / "b", max_bytes=200_000)
    assert [p.sha256 for p in a] == [p.sha256 for p in b]


def test_manifest_matches_parts(tmp_path, batch_dir):
    parts = package_batch("b001", iter_resources(batch_dir), tmp_path / "out", max_bytes=200_000)
    m = tmp_path / "manifest.csv"
    write_manifest("b001", parts, m)
    rows = list(csv.DictReader(m.open()))
    assert sum(int(r["expected_rows"]) for r in rows) == 20_200
    assert {r["file_name"] for r in rows} == {p.name for p in parts}


def test_wrong_resource_type_is_rejected(tmp_path):
    d = tmp_path / "fhir"
    d.mkdir()
    (d / "Patient.ndjson").write_text(json.dumps({"resourceType": "Observation", "id": "x"}) + "\n")
    try:
        list(iter_resources(d, ["Patient"]))
    except ValueError as e:
        assert "expected Patient" in str(e)
    else:
        raise AssertionError("mismatched resourceType was accepted")
