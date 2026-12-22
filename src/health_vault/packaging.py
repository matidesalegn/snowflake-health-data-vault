"""Package Synthea FHIR bulk output into gzip NDJSON parts for a Snowflake stage.

All resource types go into the same files (each line keeps its `resourceType`), because the raw
layer is a single VARIANT table. Parts are capped in compressed size so each one can go through
a browser upload or `PUT` comfortably. A manifest lists rows per resource type per part, and the
warehouse reconciles its raw counts against it.
"""

from __future__ import annotations

import csv
import gzip
import hashlib
import io
import json
from collections import Counter
from collections.abc import Iterable, Iterator
from dataclasses import dataclass, field
from pathlib import Path

from health_vault import RESOURCE_TYPES

DEFAULT_MAX_BYTES = 9_000_000  # compressed bytes per part
_CHECK_EVERY = 500  # lines between size checks


@dataclass
class Part:
    name: str
    path: Path
    rows: int = 0
    by_type: Counter = field(default_factory=Counter)
    size: int = 0
    sha256: str = ""


def iter_resources(batch_dir: Path, resource_types: Iterable[str] = RESOURCE_TYPES) -> Iterator[tuple[str, str]]:
    """Yield (resource_type, raw_line) for every resource of the listed types, in a stable order."""
    for rtype in resource_types:
        path = batch_dir / f"{rtype}.ndjson"
        if not path.exists():
            continue
        with path.open() as fh:
            for line in fh:
                line = line.strip()
                if not line:
                    continue
                found = json.loads(line).get("resourceType")
                if found != rtype:
                    raise ValueError(f"{path}: expected {rtype}, found {found}")
                yield rtype, line


def package_batch(
    batch_id: str,
    resources: Iterable[tuple[str, str]],
    out_dir: Path,
    max_bytes: int = DEFAULT_MAX_BYTES,
) -> list[Part]:
    """Write `fhir_<batch>_partNN.ndjson.gz` files of at most about `max_bytes` each."""
    out_dir.mkdir(parents=True, exist_ok=True)
    parts: list[Part] = []
    raw: io.BufferedWriter | None = None
    gz: gzip.GzipFile | None = None
    part: Part | None = None
    margin = max_bytes // 20

    def open_part() -> None:
        nonlocal raw, gz, part
        name = f"fhir_{batch_id}_part{len(parts) + 1:02d}.ndjson.gz"
        part = Part(name=name, path=out_dir / name)
        raw = part.path.open("wb")
        # mtime=0 keeps the output byte-identical between runs, so re-packaging the same data
        # produces the same files (and COPY INTO skips them).
        gz = gzip.GzipFile(filename="", mode="wb", fileobj=raw, compresslevel=6, mtime=0)
        parts.append(part)

    def close_part() -> None:
        assert gz is not None and raw is not None and part is not None
        gz.close()
        raw.close()
        data = part.path.read_bytes()
        part.size = len(data)
        part.sha256 = hashlib.sha256(data).hexdigest()

    for rtype, line in resources:
        if gz is None:
            open_part()
        assert gz is not None and raw is not None and part is not None
        gz.write(line.encode() + b"\n")
        part.rows += 1
        part.by_type[rtype] += 1
        if part.rows % _CHECK_EVERY == 0:
            gz.flush()
            if raw.tell() >= max_bytes - margin:
                close_part()
                gz = None
    if gz is not None:
        close_part()
    return parts


def write_manifest(batch_id: str, parts: list[Part], path: Path) -> None:
    """Append one CSV row per (batch, part, resource type). The file doubles as a dbt seed."""
    new = not path.exists()
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a", newline="") as fh:
        w = csv.writer(fh)
        if new:
            w.writerow(["batch_id", "file_name", "resource_type", "expected_rows", "file_bytes", "file_sha256"])
        for p in parts:
            for rtype in sorted(p.by_type):
                w.writerow([batch_id, p.name, rtype, p.by_type[rtype], p.size, p.sha256])
