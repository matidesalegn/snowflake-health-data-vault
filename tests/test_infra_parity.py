"""Terraform and the SQL bootstrap must create the same named objects with the same settings."""

import re

from tests.conftest import ROOT

TF = ROOT / "infra/terraform"
SQL = (ROOT / "infra/sql/bootstrap.sql").read_text()
tf = "\n".join(p.read_text() for p in TF.glob("*.tf"))
tfvars_default = dict(re.findall(r'variable "(\w+)" \{[^}]*?default\s*=\s*"?([\w]+)"?', tf, re.S))


def test_warehouses_roles_schemas_match():
    prefix = tfvars_default["prefix"]
    for wh in re.search(r"warehouses = \{(.*?)\}", tf, re.S).group(1).split("\n"):
        m = re.match(r"\s*(\w+)\s*=", wh)
        if m:
            assert f"CREATE WAREHOUSE IF NOT EXISTS {prefix}_{m.group(1)}_WH" in SQL
    for role in ["LOADER", "TRANSFORMER", "ANALYST", "CLINICIAN"]:
        assert f"{role} " in tf and f"CREATE ROLE IF NOT EXISTS {prefix}_{role}" in SQL
    schemas = re.findall(r"^\s{4}(\w+)\s+=\s+\"", re.search(r"schemas = \{(.*?)\n  \}", tf, re.S).group(1), re.M)
    assert len(schemas) == 8
    for s in schemas:
        assert f"CREATE SCHEMA IF NOT EXISTS HEALTH_VAULT.{s} " in SQL


def test_warehouse_settings_and_monitor_match():
    assert tfvars_default["warehouse_size"] == "XSMALL" and SQL.count("WAREHOUSE_SIZE = XSMALL") == 3
    assert tfvars_default["auto_suspend_seconds"] == "60" and SQL.count("AUTO_SUSPEND = 60") == 3
    assert f"CREDIT_QUOTA = {tfvars_default['monthly_credit_quota']}" in SQL
    for pct, action in [(50, "NOTIFY"), (75, "NOTIFY"), (90, "SUSPEND"), (100, "SUSPEND_IMMEDIATE")]:
        assert f"ON {pct} PERCENT DO {action}" in SQL
    assert "notify_triggers           = [50, 75]" in tf and "suspend_trigger           = 90" in tf


def test_masking_policies_match():
    for name in ["PHI_STRING_MASK", "PHI_DATE_MASK", "PHI_FLOAT_MASK"]:
        assert f'"{name}"' in tf and f"GOVERNANCE.{name}" in SQL
    tf_values = re.search(r"allowed_values = \[(.*?)\]", tf, re.S).group(1)
    for v in re.findall(r'"(\w+)"', tf_values):
        assert f"'{v}'" in SQL
    for branch in [
        "SHA2(VAL, 256)",
        "'XXX-XX-' || RIGHT(VAL, 4)",
        "LEFT(VAL, 3) || '**'",
        "DATE_FROM_PARTS(YEAR(VAL), 1, 1)",
        "ROUND(VAL, 1)",
    ]:
        assert branch in tf and branch in SQL


def test_phi_categories_used_in_dbt_are_allowed():
    allowed = set(re.findall(r'"(\w+)"', re.search(r"allowed_values = \[(.*?)\]", tf, re.S).group(1)))
    used = set()
    for y in (ROOT / "dbt").glob("**/*.yml"):
        if "dbt_packages" in y.parts:
            continue
        used |= set(re.findall(r"phi:\s*(\w+)", y.read_text()))
    assert used and used <= allowed
