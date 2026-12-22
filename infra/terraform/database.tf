locals {
  schemas = {
    RAW            = "FHIR resources as loaded, one VARIANT row per resource"
    STAGING        = "dbt views: typed FHIR columns, then hash keys and hash diffs"
    RAW_VAULT      = "Data Vault 2.0 hubs, links, satellites and transactional links (automate_dv)"
    BUSINESS_VAULT = "Derived rules on top of the raw vault (Snowpark readmission flags)"
    SNAPSHOTS      = "dbt snapshots (SCD type 2)"
    MARTS          = "Kimball star schema for analysts"
    GOVERNANCE     = "Tags and masking policies"
    OPS            = "dbt project object, project files stage, run log"
  }
}

resource "snowflake_database" "vault" {
  name                        = var.database_name
  comment                     = "Synthetic FHIR health data vault (Synthea). No real patients."
  data_retention_time_in_days = 1
}

resource "snowflake_schema" "this" {
  for_each = local.schemas

  database = snowflake_database.vault.name
  name     = each.key
  comment  = each.value
  # Managed access: only the schema owner (and roles with MANAGE GRANTS) can grant on objects
  # inside, so a transformer cannot grant itself or analysts access to raw PHI.
  with_managed_access = contains(["RAW", "RAW_VAULT", "MARTS", "GOVERNANCE"], each.key) ? "true" : "false"
}

resource "snowflake_file_format" "fhir_ndjson" {
  database          = snowflake_database.vault.name
  schema            = snowflake_schema.this["RAW"].name
  name              = "FHIR_NDJSON"
  format_type       = "JSON"
  compression       = "GZIP"
  strip_outer_array = false
  comment           = "One FHIR resource per line, gzip"
}

resource "snowflake_stage" "fhir_landing" {
  database    = snowflake_database.vault.name
  schema      = snowflake_schema.this["RAW"].name
  name        = "FHIR_LANDING"
  directory   = "ENABLE = true"
  file_format = "FORMAT_NAME = ${snowflake_database.vault.name}.${snowflake_schema.this["RAW"].name}.${snowflake_file_format.fhir_ndjson.name}"
  comment     = "Internal stage for Synthea bulk FHIR parts: batch=<id>/fhir_<id>_partNN.ndjson.gz"
}

resource "snowflake_stage" "dbt_src" {
  database  = snowflake_database.vault.name
  schema    = snowflake_schema.this["OPS"].name
  name      = "DBT_SRC"
  directory = "ENABLE = true"
  comment   = "dbt project files for CREATE DBT PROJECT ... FROM this stage"
}
