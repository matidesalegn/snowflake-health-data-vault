"""Bundle the dbt project (with vendored packages) into dbt_project.tar.gz for the OPS stage.

Leaves out target/, logs/ and anything git-ignored. Run scripts/vendor_dbt_packages.sh first.
Usage: python scripts/package_dbt_project.py [--out data/dbt_project.tar.gz]
"""

from __future__ import annotations

import argparse
import tarfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DBT = ROOT / "dbt"
SKIP_DIRS = {"target", "logs", ".git", "integration_tests", "docs", "__pycache__"}
SKIP_FILES = {".user.yml", "package-lock.yml"}


def project_files(base: Path = DBT) -> list[Path]:
    files = []
    for path in sorted(base.rglob("*")):
        rel = path.relative_to(base)
        if any(part in SKIP_DIRS for part in rel.parts) or not path.is_file() or path.name in SKIP_FILES:
            continue
        files.append(path)
    return files


def build(out: Path) -> int:
    if not (DBT / "dbt_packages" / "automate_dv").exists():
        raise SystemExit("dbt/dbt_packages is empty: run scripts/vendor_dbt_packages.sh first")
    out.parent.mkdir(parents=True, exist_ok=True)
    files = project_files()
    with tarfile.open(out, "w:gz") as tar:
        for f in files:
            info = tar.gettarinfo(f, arcname=str(f.relative_to(DBT)))
            info.mtime, info.uid, info.gid, info.uname, info.gname = 0, 0, 0, "", ""
            with f.open("rb") as fh:
                tar.addfile(info, fh)
    return len(files)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, default=ROOT / "data" / "dbt_project.tar.gz")
    args = ap.parse_args()
    n = build(args.out)
    print(f"{n} files -> {args.out} ({args.out.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
