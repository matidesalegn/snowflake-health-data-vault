# Snowflake health data vault

Synthetic patient records (Synthea, FHIR R4) loaded into Snowflake and modelled the way a
regulated data team would: a Data Vault 2.0 core built with dbt and automate_dv, Kimball marts
with SCD type 2 history on top, protected health information (PHI) masked by tag so an analyst
and a clinician see different values in the same table, one Snowpark Python step, one dynamic
table, dbt tests plus Great Expectations, and the account itself (warehouses, roles, masking
policies, resource monitor) defined in Terraform. Every number below comes from runs on a
Snowflake Enterprise trial account on 22 December 2026, and the whole project used about
**0.55 credits**.

![Walkthrough](docs/images/walkthrough.gif)

[Watch the 1080p walkthrough (MP4)](docs/video/walkthrough.mp4) or [on YouTube](https://youtu.be/MSU9-phz9sI). It is a captioned slideshow made
from screenshots of the Snowflake runs and figures from this README, not a screen recording.

All data is synthetic. No real person appears anywhere in this repository or in the account.

```
make data       # generate two Synthea batches and package them for the stage
make package    # dbt project archive (packages vendored) + Great Expectations archive
# then, in a Snowsight worksheet: infra/sql/bootstrap.sql, scripts/sql/01 ... 08
```

## Architecture

```mermaid
flowchart LR
  SY[Synthea<br/>FHIR R4 bulk NDJSON<br/>batch b001, b002] -->|gzip parts +<br/>load manifest| ST[(stage<br/>RAW.FHIR_LANDING)]
  ST -->|COPY INTO<br/>RAW.LOAD_BATCH| RAW[(RAW.FHIR_RESOURCES<br/>one VARIANT row<br/>per resource)]
  subgraph dbt[dbt Project on Snowflake, HV_TRANSFORM_WH]
    STG[staging views<br/>typed, hashed keys]
    RV[raw vault<br/>4 hubs, 1 link,<br/>5 satellites, 5 nh_links]
    BV[business vault<br/>readmissions in<br/>Snowpark Python]
    SN[snapshot<br/>snap_patient SCD2]
    M[marts<br/>dim_patient, dim_patient_history,<br/>fct_encounter, fct_observation, ...]
  end
  DT[dt_encounters_daily<br/>dynamic table,<br/>incremental, lag 1 day]
  GX[OPS.RUN_GX_SUITES<br/>Great Expectations<br/>in Snowpark]
  RAW --> STG --> RV --> BV --> M
  RV --> SN --> M
  RV --> DT
  M --> GX
  TAG{{GOVERNANCE.PHI tag<br/>3 masking policies}} -.-> M
  TAG -.-> RV
  M --> AN[HV_ANALYST<br/>masked]
  M --> CL[HV_CLINICIAN<br/>clear]
```

| Layer | Schema | What is in it | Built by |
|---|---|---|---|
| landing | `RAW` stage `FHIR_LANDING` | gzip NDJSON parts, one folder per batch | upload |
| raw | `RAW.FHIR_RESOURCES` | every FHIR resource as `VARIANT`, with batch, file and row number | `RAW.LOAD_BATCH('b00n')`, a Snowflake Scripting procedure around `COPY INTO` |
| staging | `STAGING` | 9 typed views plus 9 hashed views for automate_dv | dbt views |
| raw vault | `RAW_VAULT` | hubs (patient, encounter, practitioner, organization), `link_encounter`, satellites (patient PII, patient demographics, encounter, practitioner, organization), non-historised links for conditions, observations, medication requests, procedures, immunizations | dbt incremental, automate_dv 0.12 |
| business vault | `BUSINESS_VAULT` | current patient and encounter state, `bv_encounter_readmissions` | dbt; readmissions is a dbt Python model (Snowpark) |
| history | `SNAPSHOTS` | `snap_patient` | dbt snapshot |
| marts | `MARTS` | `dim_patient`, `dim_patient_history`, `dim_date`, `dim_organization`, `dim_practitioner`, 4 fact tables, `dt_encounters_daily` | dbt tables and one dynamic table |
| governance | `GOVERNANCE` | `PHI` tag and its masking policies | Terraform (or `bootstrap.sql`) |
| ops | `OPS` | dbt project object, source stage, `GX_RESULTS` | scripts |

Why a vault in the middle and a star at the edge, why tag-based masking, and the other design
choices are in [docs/decisions.md](docs/decisions.md).

## Results

### The data

Two batches from Synthea with fixed seeds. Batch 2 adds 233 new patients and re-sends 128
existing ones with changed details (60 moved house, 40 changed marital status, 30 changed
phone number, 8 died), which is what exercises the satellites and the SCD2 snapshot.

| | Batch b001 | Batch b002 | Total |
|---|---:|---:|---:|
| Files (gzip parts) | 8 (58.6 MB) | 2 | 10 |
| FHIR resources loaded into `RAW` | 986,793 | 195,904 | **1,182,697** |
| Patients | 1,160 | 233 new + 128 changed | 1,393 |
| Load time on an XSMALL warehouse | 12 s | not timed | |

Every per-resource count in `RAW` matched the generator's own count (a dbt test reconciles
them against the upload manifest on every build). Loading a batch a second time processed 0
files: `COPY INTO` load metadata makes the load idempotent.

### Row counts per layer

| Object | After b001 | After b002 |
|---|---:|---:|
| `hub_patient` | 1,160 | 1,393 |
| `hub_encounter` / `link_encounter` | 67,904 | 82,084 |
| `hub_practitioner` / `hub_organization` | 753 | 794 |
| `sat_patient_pii` | 1,160 | 1,482 |
| `sat_patient_demographics` | 1,160 | 1,441 |
| `sat_encounter_details` | 67,904 | 82,084 |
| `nhl_observation` | 603,543 | 721,134 |
| `nhl_procedure` | 189,877 | 228,351 |
| `nhl_condition` | 41,678 | 50,210 |
| `nhl_medication_request` | 57,951 | 69,533 |
| `nhl_immunization` | 16,536 | 19,996 |
| `snap_patient` / `dim_patient_history` | 1,160 | 1,521 |
| `dim_patient` | 1,160 | 1,393 |
| `fct_encounter` | 67,904 | 82,084 |
| `fct_observation` (numeric results) | 467,655 | 561,064 |
| `dt_encounters_daily` | 63,978 | 76,814 |

- Satellites only grew where something changed: `sat_patient_pii` gained 233 rows for new
  patients plus 89 for patients whose address or phone number changed, and it holds exactly
  two load times, one per batch.
- `dim_patient_history` holds a second version for exactly the 128 changed patients, with one
  open version per patient (tested).
- 1,342 inpatient stays, 270 followed by a readmission within 30 days (20.1%), 15 stays that
  overlap the next one and are not counted. The Snowpark rule and a SQL `LEAD()` version of it
  agree row for row (tested).

### Builds

The whole dbt project runs inside Snowflake as a dbt Project object (`EXECUTE DBT PROJECT`,
dbt 1.9.4): 2 seeds, 21 views, 15 incremental models, 10 tables, 1 snapshot, 1 dynamic table
and 89 tests.

| Build | Result | Time (XSMALL) |
|---|---|---:|
| b001, first try | 137 of 139 passed (two real bugs, below) | 33 s |
| b001 after the fixes | **139 of 139 passed** | 40 s |
| b002 | **139 of 139 passed** | 39 s |
| Rerun with no new data | **139 of 139 passed**, satellite and snapshot counts unchanged | about 40 s |

The two failures on the first try were real findings, not flaky tests:

1. The manifest test counted batch b002, which was not loaded yet. It now reconciles only
   batches present in `RAW`.
2. 3,954 encounters pointed at dates missing from `dim_date`. The calendar started in 1990,
   but Synthea keeps encounters back to 1918. The calendar now starts in 1900.

### Masking

The same three rows of `dim_patient`, queried by each role. No grant differs between the two
roles; the masking policies on the `PHI` tag decide what each sees. Names and street addresses
are hidden, SSNs and phone numbers keep the last four digits, ZIP codes keep three digits and
birth and death dates keep the year, coordinates keep one decimal. This is masking by role, not
full HIPAA de-identification: clinical dates stay exact and ages over 89 are not grouped.

![HV_ANALYST sees masked PHI](docs/images/masking_analyst.png)

![HV_CLINICIAN sees the same rows in clear](docs/images/masking_clinician.png)

`HV_ANALYST` also has no access to `RAW` or `RAW_VAULT` at all: the query fails with "Schema
'HEALTH_VAULT.RAW_VAULT' does not exist or not authorized". One catch worth knowing: Snowsight
sessions start with `USE SECONDARY ROLES ALL`, so a user who also holds `ACCOUNTADMIN` gets
through on a secondary role until secondary roles are turned off. The masking policies test
`CURRENT_ROLE()` for exactly this reason, so secondary roles never unmask data.

The masking has no gap while a build runs. dbt normally creates a table with its data and runs
the post-hook afterwards, which left the two patient tables readable in clear for a moment on
every build. They now use a small materialization of their own,
[`masked_table`](dbt/macros/masked_table.sql): create empty, tag, load, then swap with the live
table. A unit test replays those statements in order and fails if an analyst could read an
untagged column after any of them. It replaces dbt's own functions with stand-ins, so only a
build proves the whole. This change, and the tag on the death date, came after the
runs reported here and have not been run on Snowflake yet.

### Dynamic table

`dt_encounters_daily` refreshes incrementally (`refresh_mode = INCREMENTAL`), with a one-day
target lag and no scheduler. A manual refresh after the rerun took 3 seconds. Getting there
needed one redesign, explained in [decision 7](docs/decisions.md): the first version read
`fct_encounter`, and its refresh failed because dbt's `CREATE OR REPLACE` of a table model
drops the change tracking an incremental dynamic table needs. It now reads the insert-only raw
vault.

### Great Expectations

Four suites, 25 expectations, all passing, run inside Snowflake by a Snowpark procedure with
`great-expectations` 1.8.0 from Snowflake's Anaconda channel (15 s including environment
setup). Results are kept in `OPS.GX_RESULTS`.

| Suite | Rows checked | Expectations | Checks |
|---|---:|---:|---|
| `dim_patient` | 1,393 | 8 | unique keys, gender set, age 0 to 125, SSN format, Massachusetts only, name variety |
| `fct_encounter` | 82,084 | 6 | unique keys, encounter classes, length 0 to a year, ambulatory care most common |
| `bv_encounter_readmissions` | 1,342 | 3 | unique stays, boolean flag, readmission rate between 2% and 40% |
| `fct_observation_vitals` | 125,149 | 8 | height, weight, BMI, heart rate, breathing rate, temperature and pain score inside physiological ranges, per LOINC code |

![Great Expectations results in Snowflake](docs/images/gx_results.png)

### Credits and cost

Measured with `INFORMATION_SCHEMA.WAREHOUSE_METERING_HISTORY` and `QUERY_HISTORY` after the
last build (`scripts/sql/07_credits.sql`). It covers everything above: two loads, five dbt
builds, the masking demo and the checks.

| Warehouse | Compute credits | Cloud services credits | Queries | Busy time |
|---|---:|---:|---:|---:|
| `HV_LOAD_WH` | 0.1075 | 0.0012 | 36 | 43 s |
| `HV_TRANSFORM_WH` | 0.3726 | 0.0317 | 2,875 | 13 min 30 s |
| `HV_ANALYTICS_WH` | 0.0349 | 0.0012 | 104 | |
| **Total** | **0.515** | **0.034** | | |

Cloud services stayed under 10% of compute, which Snowflake does not bill. The warehouses are
XSMALL, suspend after 60 seconds, and share a resource monitor with a 20-credit monthly quota
(notify at 50% and 75%, suspend at 90%, kill at 100%). The 2,875 queries on the transform
warehouse are dbt's: every model and test is its own statement.

## How it was run

The account was set up and every step ran from a Snowsight worksheet, as SQL:

1. [`infra/sql/bootstrap.sql`](infra/sql/bootstrap.sql): database, schemas, warehouses,
   roles, grants, the `PHI` tag and masking policies, the resource monitor. It mirrors the
   Terraform configuration object for object, and a unit test fails if the two drift apart.
2. [`01_raw_table.sql`](scripts/sql/01_raw_table.sql) and
   [`02_load_batch.sql`](scripts/sql/02_load_batch.sql): raw table, landing stage and the load
   procedure. Batch files are uploaded to the stage with Snowsight's upload dialog.
3. [`03_deploy_dbt_project.sql`](scripts/sql/03_deploy_dbt_project.sql): a small Python
   procedure unpacks the dbt archive on a stage and `CREATE DBT PROJECT` takes it from there.
4. [`04_build.sql`](scripts/sql/04_build.sql) after each batch,
   [`05_masking_demo.sql`](scripts/sql/05_masking_demo.sql),
   [`06_run_report.sql`](scripts/sql/06_run_report.sql),
   [`07_credits.sql`](scripts/sql/07_credits.sql),
   [`08_great_expectations.sql`](scripts/sql/08_great_expectations.sql).

The Terraform configuration in [`infra/terraform`](infra/terraform) (Snowflake provider 2.x,
key-pair auth from environment variables) passes `terraform fmt`. The CI workflow is set
up to validate it, with a plan on pull requests and an apply on `main` once repository secrets and
a remote state backend are set, but the workflow has not run on GitHub yet, so the configuration
has not been validated against the provider. It was not applied to this account: the
build machine had no network route to
Snowflake's API, so the identical SQL bootstrap did the job. For the same reason the key-pair
service user in [`00_service_user.sql`](scripts/sql/00_service_user.sql) is ready but was not
needed.

Things that differ from the documentation and cost me time, so they are written down:

- Snowsight's upload dialog stores files under generated names (`upload-<hash>.gz`), so the
  load procedure matches `*.gz` per batch folder rather than file names, and code that Python
  must import by name travels inside a `.tar.gz` that a procedure unpacks.
- New accounts can default to ADAPTIVE warehouses, which ignore `WAREHOUSE_SIZE`;
  `bootstrap.sql` sets `WAREHOUSE_TYPE = 'STANDARD'` explicitly.
- A Snowflake Scripting procedure that returns a table cannot `RETURN TABLE(SELECT ...)`, and
  `COPY INTO` with nothing new to load returns a different result shape. The load procedure
  reads `RESULT_SCAN` through `OBJECT_CONSTRUCT(*)` so both shapes work.

Cortex AI is left out: Snowflake disables AI functions on trial accounts without a payment
method.

## Repository

```
infra/terraform/      warehouses, roles, grants, schemas, tag + masking policies, resource monitor
infra/sql/            the same objects as one SQL script
scripts/              Synthea generation, batch packaging, dbt and GX archives, numbered SQL steps
dbt/                  staging, raw_vault, business_vault (Snowpark model), snapshots, marts, tests
quality/              Great Expectations suites and their Snowpark handler
src/health_vault/     batch packaging and change generation (unit-tested)
tests/                pytest: packaging, changes, readmission rule, GX suites, masking order, Terraform/SQL parity
docs/                 design decisions, screenshots
```

```
make install && make test    # 25 tests, no Snowflake needed
make lint
```

## What I'd do in production

- **Terraform as the only way in.** Remote state with locking (S3 and DynamoDB, or Terraform
  Cloud), a service user per pipeline with key-pair auth and keys in a secrets manager, and the
  SQL bootstrap deleted. Apply from CI only, after a reviewed plan.
- **Orchestration and CI for dbt.** Load on file arrival (Snowpipe with an event notification,
  or Snowpipe Streaming for a live feed) and run `dbt build` from a scheduler or a Snowflake
  task. Slim CI on pull requests (`state:modified+` against production artifacts) in a
  zero-copy clone of the database.
- **Real FHIR at volume.** Thousands of patients is small. At millions, cluster or partition
  the raw table by load date, make staging incremental, and move the satellites' full staging
  scan to a delta window.
- **Governance beyond masking.** Row access policies by care site or consent, object tagging
  for retention, access history reviews, a separate account or database for identified data,
  and the analyst role granted through an approval workflow rather than by hand.
- **Monitoring.** Alerts on resource monitor thresholds, failed loads and dbt test failures to
  the on-call channel, and the credit report as a scheduled dashboard rather than a query.
- **Data contracts with sources.** FHIR profiles validated on arrival, with rejected resources
  kept in a quarantine table and counted, so a malformed feed is visible before it reaches the
  vault.

## Licence

MIT. See [LICENSE](LICENSE).
