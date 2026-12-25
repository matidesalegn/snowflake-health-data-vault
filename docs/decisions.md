# Design decisions

## 1. One raw table for every FHIR resource type

`RAW.FHIR_RESOURCES` holds one row per resource with the whole resource in a `VARIANT`, plus
the batch, the file and the row number it came from. Adding a resource type later needs no new
table, no `COPY` change and no schema migration: staging just reads another `resource_type`.
The raw layer stays a faithful copy of what arrived (the PHI included), and everything typed
lives in dbt, where it is tested. The table is clustered by `RESOURCE_TYPE` because every
staging view filters on it.

`COPY INTO` keeps 64 days of load metadata per file, so reloading a batch is a no-op. The
packaging script writes byte-identical gzip files for identical input (`mtime=0`), which keeps
that guarantee when files are rebuilt.

## 2. Data Vault in the middle, Kimball at the edge

The raw vault (automate_dv) is insert-only and keyed by hashes of business keys, which is what
makes it cheap to load incrementally and safe to rebuild: hubs never change, satellites only
gain a row when the hash diff of their payload changes, and every row carries its load time and
record source. Analysts do not query it. They get a star schema in `MARTS`, built from the vault
with ordinary SQL, so the vault can absorb new sources without breaking dashboards.

- **Hubs:** patient, encounter, practitioner, organization.
- **Link:** `link_encounter` ties an encounter to its patient, practitioner and organization.
- **Satellites:** patient PII and patient demographics are split, so the PHI sits in one
  narrow table that is easy to tag and easy to keep out of most queries. Encounter,
  practitioner and organization have one satellite each.
- **Non-historised links** for clinical events (conditions, observations, medication requests,
  procedures, immunizations). An observation is recorded once and never edited, so a hub plus
  a satellite per event would only add joins. automate_dv 0.12's `nh_link` inserts each event
  once, keyed by its own hash.

MD5 hash keys (`BINARY(16)`) rather than SHA-256: at a few million keys a collision is not a
practical risk, and the keys are half the size in every join. The marts expose them as hex
strings because BI tools handle `VARCHAR` keys better than `BINARY`.

## 3. Satellites load the whole staging history; the satellite decides what is new

Staging is not filtered to "the latest batch". Every build stages every batch, and the
satellite macro compares each record with the previous one for the same key, ordered by load
time, and with the latest row already in the table. So a build after batch 2 adds only the
128 patients whose details changed, and a full rebuild from an empty schema produces exactly
the same history. `apply_source_filter` skips staging rows older than what the satellite
already holds.

## 4. Two kinds of history: satellites and an SCD2 snapshot

Satellites keep every version by load time, which is the auditor's view (what did we know, and
when). Analysts usually want the business view (what was true, from when), so a dbt snapshot
over the current patient state builds `dim_patient_history` with `valid_from` taken from the
source's effective date (`meta.lastUpdated`, or the batch's extract date). The tests check that
every patient has exactly one open version and that no version ends before it starts.

## 5. Tag-based masking instead of per-column policies

Three masking policies (text, date, float) are attached to one tag, `GOVERNANCE.PHI`. dbt sets
the tag on a column from its `meta.phi` value in the model's YAML (`name`, `record_id`,
`identifier`, `dob`, `contact`, `address`, `zip`, `geo`), and the text policy reads the tag value
to pick how to mask: names and addresses are hidden, SSNs keep the last four digits, ZIP codes
keep three digits, birth and death dates keep the year, coordinates
keep one decimal place, and record identifiers become a SHA-256 hash so analysts can still count
and join patients without seeing who they are.

A new PHI column needs one line of YAML, and it is masked in every table that carries the tag.
The tag has to be there before the rows are: `HV_ANALYST` can read a mart from the instant it
exists (a future grant), so a post-hook that tags a finished table is a moment too late. The two
patient marts use the `masked_table` materialization, which creates an empty table beside the live
one, tags it, loads it and swaps the two. The post-hook stays as a second line of defence, and it
tags the vault and the snapshot, which analysts cannot read.

The policies test `CURRENT_ROLE()`, not `IS_ROLE_IN_SESSION()`, so a user who also holds the
clinician role cannot unmask an analyst session through secondary roles; even `ACCOUNTADMIN` sees masked values. The transformer role sees clear values because
it has to build the marts from them.

## 6. Snowpark for the one rule that reads better as code

The 30-day readmission flag is a window over each patient's inpatient stays. It is written as
a dbt Python model with the Snowpark DataFrame API (no pandas, so it runs where the data is,
on the warehouse), unit-tested on Snowpark's local emulator, and cross-checked in Snowflake by
a SQL test that computes the same rule with `LEAD()` and fails on any difference. Stays that
overlap the next stay (Synthea produces a few) are flagged and not counted as readmissions.

## 7. A dynamic table for the one aggregate that should stay fresh by itself

`dt_encounters_daily` is a dynamic table with incremental refresh and a one-day target lag.
Snowflake refreshes it on its own, with no scheduler, and an incremental refresh only touches
what changed. Everything else is rebuilt by dbt on each batch.

It reads the raw vault (`sat_encounter_details` and `link_encounter`), not `fct_encounter`. The
first version read the fact table and its refresh failed with "change tracking is not enabled
or has been missing": dbt rebuilds table models with `CREATE OR REPLACE`, which throws away the
change-tracking history an incremental dynamic table depends on. The raw vault is insert-only
(incremental models that dbt never replaces), so its change tracking survives every build. Two
more things learnt on the way: dbt does not notice a changed query in a dynamic table model, so
the new version had to be deployed once with `--full-refresh` on that one model, and Snowflake
accepts `QUALIFY ROW_NUMBER()` in an incremental dynamic table.

## 8. dbt tests and Great Expectations do different jobs

dbt tests guard structure: keys unique and not null, every link and event pointing at a hub
row, one open SCD2 version per patient, raw row counts equal to the upload manifest, and the
Snowpark rule equal to its SQL twin. Great Expectations guards plausibility: vital signs within
physiological ranges per LOINC code, encounter classes and lengths, a readmission rate inside a
believable band, row-count floors.

The GX suites run on pandas DataFrames, so the same code runs in the local tests on fixtures
and inside Snowflake: `OPS.RUN_GX_SUITES` is a Snowpark Python procedure that imports `gx_suite.py` from a
stage and uses `great-expectations` 1.8.0 from Snowflake's Anaconda channel, so nothing is
pip-installed and no data leaves the account. Results land in `OPS.GX_RESULTS`, one row per
suite per run. The package list has to be `snowflake-snowpark-python[pandas]`, not
`snowflake-snowpark-python` plus `pandas`: without the extra, the resolver picks a pandas and
pyarrow pair the connector refuses, and `to_pandas()` fails with "pandas is not installed".

## 9. Small warehouses that stop quickly, and a monitor that stops them for good

Three XSMALL warehouses (load, transform, analytics) suspend after 60 seconds and share one
resource monitor: notify at 50% and 75% of 20 credits a month, suspend at 90%, kill running
queries at 100%. Separate warehouses make the credit report per stage of the pipeline exact
and stop an analyst's query from slowing a build.

## 10. Cortex left out

The plan had one Cortex AI SQL call. Snowflake disables AI functions on trial accounts with no
payment method, and this project runs on a free trial, so the step is not in the build.
