"""No mart may hold patient rows that are not masked yet, not even for a moment.

HV_ANALYST can read any table in MARTS from the instant it exists (future grant). So this test
renders the SQL a build sends for each mart with PHI columns, replays it statement by statement
on a small model of Snowflake, and after every statement asks what an analyst could read.
"""

import re
from types import SimpleNamespace as Ns

import jinja2
import pytest
import yaml

from tests.conftest import ROOT

MARTS = ROOT / "dbt/models/marts"
MODELS = {m["name"]: m for m in yaml.safe_load((MARTS / "_marts.yml").read_text())["models"]}
PHI = {
    name: {c["name"].upper() for c in m.get("columns", []) if (c.get("meta") or {}).get("phi")}
    for name, m in MODELS.items()
}
PHI = {name: columns for name, columns in PHI.items() if columns}


class Relation:
    """The part of dbt's relation object that the materialization uses."""

    is_table = True

    def __init__(self, name: str) -> None:
        self.identifier = name

    def incorporate(self, path: dict | None = None, **_) -> "Relation":
        return Relation((path or {}).get("identifier", self.identifier))

    def __str__(self) -> str:
        return self.identifier


def macros(model: str, live_exists: bool, sent: list[str]):
    """The project's macros for one model, with stand-ins for dbt's own functions.

    What the materialization sends to Snowflake is added to `sent`.
    """
    source = "".join(p.read_text() for p in sorted((ROOT / "dbt/macros").glob("*.sql")))
    # Plain Jinja has no materialization tag, so that block runs here as an ordinary macro.
    source = re.sub(r"\{% materialization masked_table, .*? %\}", "{% macro build() %}", source)
    source = source.replace("{% endmaterialization %}", "{% endmacro %}")
    env = jinja2.Environment(extensions=["jinja2.ext.do"])  # noqa: S701 - renders SQL, not HTML
    columns = {c["name"]: Ns(meta=c.get("meta")) for c in MODELS[model]["columns"]}
    env.globals.update(
        model=Ns(columns=columns),
        this=Relation(model),
        target=Ns(database="HEALTH_VAULT"),
        adapter=Ns(quote=lambda name: f'"{name}"'),
        load_cached_relation=lambda relation: relation if live_exists else None,
        statement=lambda name, caller: sent.append(caller()) or "",
        run_hooks=lambda hooks: "",  # build_statements adds the post-hook
        compiled_code="select 1 as x",
        set_query_tag=lambda: "",
        unset_query_tag=lambda tag: "",
    )
    env.globals["return"] = lambda value: ""
    return env.from_string(source).module


def build_statements(model: str, live_exists: bool) -> list[str]:
    """What dbt sends for the model: the materialization, then the post-hook."""
    sent: list[str] = []
    module = macros(model, live_exists, sent)
    if "materialized='masked_table'" in (MARTS / f"{model}.sql").read_text():
        module.build()
    else:  # dbt-snowflake's own table materialization
        sent.append(f"create or replace transient table {model} as (select 1 as x)")
    return [s.strip() for s in ";".join([*sent, module.apply_phi_tags()]).split(";") if s.strip()]


def exposed_after_each_step(model: str, live_exists: bool) -> list[tuple[str, set[str]]]:
    """(statement, PHI columns an analyst could read in clear once it has run)."""
    tables = {model: Ns(rows=True, tagged=set(PHI[model]))} if live_exists else {}
    steps = []
    for s in build_statements(model, live_exists):
        if m := re.match(r"create or replace transient table (\S+) as\b", s):
            tables[m[1]] = Ns(rows=not s.endswith("limit 0"), tagged=set())
        elif m := re.match(r'alter table (\S+) modify column "(\w+)" set tag HEALTH_VAULT.GOVERNANCE.PHI', s):
            tables[m[1]].tagged.add(m[2])
        elif m := re.match(r"insert into (\S+)", s):
            tables[m[1]].rows = True
        elif m := re.match(r"alter table (\S+) swap with (\S+)", s):
            tables[m[1]], tables[m[2]] = tables[m[2]], tables[m[1]]
        elif m := re.match(r"alter table (\S+) rename to (\S+)", s):
            assert m[2] not in tables
            tables[m[2]] = tables.pop(m[1])
        elif m := re.match(r"drop table (\S+)", s):
            del tables[m[1]]
        else:
            assert s in {"begin", "commit", "select 1"}, f"unexpected statement: {s}"
        exposed = set().union(*(PHI[model] - t.tagged for t in tables.values() if t.rows), set())
        steps.append((s, exposed))
    assert set(tables) == {model} and tables[model].rows, "the build must leave one loaded table"
    return steps


@pytest.mark.parametrize("live_exists", [False, True], ids=["first build", "rebuild"])
@pytest.mark.parametrize("model", sorted(PHI))
def test_phi_is_masked_from_the_first_row(model, live_exists):
    for statement, exposed in exposed_after_each_step(model, live_exists):
        assert not exposed, f"analysts can read {sorted(exposed)} in clear after: {statement[:80]}"


def test_every_birth_and_death_date_in_the_marts_is_tagged():
    for path in MARTS.glob("dim_patient*.sql"):
        dates = set(re.findall(r"\b(birth_date|deceased_date)\b\s*,", path.read_text()))
        assert {d.upper() for d in dates} <= PHI[path.stem], path.name
