locals {
  db = snowflake_database.vault.name
  # Schemas dbt writes to.
  dbt_schemas = ["STAGING", "RAW_VAULT", "BUSINESS_VAULT", "SNAPSHOTS", "MARTS"]
  wh_for_role = {
    LOADER      = "LOAD"
    TRANSFORMER = "TRANSFORM"
    ANALYST     = "ANALYTICS"
    CLINICIAN   = "ANALYTICS"
  }
}

# Warehouses: each role gets usage on its own warehouse only.
resource "snowflake_grant_privileges_to_account_role" "warehouse_usage" {
  provider = snowflake.security
  for_each = local.wh_for_role

  account_role_name = snowflake_account_role.this[each.key].name
  privileges        = ["USAGE", "OPERATE"]
  on_account_object {
    object_type = "WAREHOUSE"
    object_name = snowflake_warehouse.this[each.value].name
  }
}

resource "snowflake_grant_privileges_to_account_role" "database_usage" {
  provider = snowflake.security
  for_each = local.roles

  account_role_name = snowflake_account_role.this[each.key].name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "DATABASE"
    object_name = local.db
  }
}

# LOADER: RAW only.
resource "snowflake_grant_privileges_to_account_role" "loader_raw" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["LOADER"].name
  privileges        = ["USAGE", "CREATE TABLE", "CREATE PROCEDURE"] # LOAD_BATCH lives in RAW
  on_schema { schema_name = "\"${local.db}\".\"RAW\"" }
}

resource "snowflake_grant_privileges_to_account_role" "loader_stage" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["LOADER"].name
  privileges        = ["READ", "WRITE"]
  on_schema_object {
    object_type = "STAGE"
    object_name = "\"${local.db}\".\"RAW\".\"${snowflake_stage.fhir_landing.name}\""
  }
}

resource "snowflake_grant_privileges_to_account_role" "loader_file_format" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["LOADER"].name
  privileges        = ["USAGE"]
  on_schema_object {
    object_type = "FILE FORMAT"
    object_name = "\"${local.db}\".\"RAW\".\"${snowflake_file_format.fhir_ndjson.name}\""
  }
}

# TRANSFORMER: read RAW, build everything downstream, own the dbt project in OPS.
resource "snowflake_grant_privileges_to_account_role" "transformer_raw_usage" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["TRANSFORMER"].name
  privileges        = ["USAGE"]
  on_schema { schema_name = "\"${local.db}\".\"RAW\"" }
}

resource "snowflake_grant_privileges_to_account_role" "transformer_raw_select_future" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["TRANSFORMER"].name
  privileges        = ["SELECT"]
  on_schema_object {
    future {
      object_type_plural = "TABLES"
      in_schema          = "\"${local.db}\".\"RAW\""
    }
  }
}

resource "snowflake_grant_privileges_to_account_role" "transformer_build" {
  provider = snowflake.security
  for_each = toset(concat(local.dbt_schemas, ["OPS"]))

  account_role_name = snowflake_account_role.this["TRANSFORMER"].name
  privileges = [
    "USAGE", "CREATE TABLE", "CREATE VIEW", "CREATE DYNAMIC TABLE",
    "CREATE PROCEDURE", "CREATE FUNCTION", "CREATE DBT PROJECT",
  ]
  on_schema { schema_name = "\"${local.db}\".\"${each.key}\"" }
}

resource "snowflake_grant_privileges_to_account_role" "transformer_dbt_src" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["TRANSFORMER"].name
  privileges        = ["READ", "WRITE"]
  on_schema_object {
    object_type = "STAGE"
    object_name = "\"${local.db}\".\"OPS\".\"${snowflake_stage.dbt_src.name}\""
  }
}

resource "snowflake_grant_privileges_to_account_role" "transformer_governance_usage" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["TRANSFORMER"].name
  privileges        = ["USAGE"]
  on_schema { schema_name = "\"${local.db}\".\"GOVERNANCE\"" }
}

# ANALYST (and CLINICIAN through inheritance): MARTS only, current and future objects.
resource "snowflake_grant_privileges_to_account_role" "analyst_marts_usage" {
  provider          = snowflake.security
  account_role_name = snowflake_account_role.this["ANALYST"].name
  privileges        = ["USAGE"]
  on_schema { schema_name = "\"${local.db}\".\"MARTS\"" }
}

resource "snowflake_grant_privileges_to_account_role" "analyst_marts_select" {
  provider = snowflake.security
  for_each = toset(["TABLES", "VIEWS", "DYNAMIC TABLES"])

  account_role_name = snowflake_account_role.this["ANALYST"].name
  privileges        = ["SELECT"]
  on_schema_object {
    future {
      object_type_plural = each.key
      in_schema          = "\"${local.db}\".\"MARTS\""
    }
  }
}
