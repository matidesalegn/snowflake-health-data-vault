# Four functional roles. CLINICIAN inherits ANALYST (same tables) and differs only in what the
# masking policies show it. Every project role rolls up to SYSADMIN so the account's admins keep
# control of the objects.
locals {
  roles = {
    LOADER      = "Loads files from the landing stage into RAW"
    TRANSFORMER = "Runs dbt: reads RAW, writes STAGING to MARTS; sees PHI in clear to build"
    ANALYST     = "Reads MARTS; PHI columns masked"
    CLINICIAN   = "Reads MARTS; PHI columns in clear"
  }
  role = { for k, _ in local.roles : k => "${var.prefix}_${k}" }
}

resource "snowflake_account_role" "this" {
  provider = snowflake.security
  for_each = local.roles

  name    = local.role[each.key]
  comment = each.value
}

resource "snowflake_grant_account_role" "clinician_inherits_analyst" {
  provider         = snowflake.security
  role_name        = snowflake_account_role.this["ANALYST"].name
  parent_role_name = snowflake_account_role.this["CLINICIAN"].name
}

resource "snowflake_grant_account_role" "to_sysadmin" {
  provider = snowflake.security
  for_each = toset(["LOADER", "TRANSFORMER", "CLINICIAN"])

  role_name        = snowflake_account_role.this[each.key].name
  parent_role_name = "SYSADMIN"
}

resource "snowflake_grant_account_role" "humans" {
  provider = snowflake.security
  for_each = { for pair in setproduct(var.human_users, keys(local.roles)) : "${pair[0]}:${pair[1]}" => pair }

  role_name = snowflake_account_role.this[each.value[1]].name
  user_name = each.value[0]
}

# Service user for dbt from CI or a laptop: key-pair only, no password, cannot use the web UI.
resource "snowflake_service_user" "dbt" {
  provider = snowflake.security
  count    = var.dbt_service_user_public_key == "" ? 0 : 1

  name              = "${var.prefix}_DBT_SVC"
  comment           = "dbt runs (key-pair auth)"
  default_role      = snowflake_account_role.this["TRANSFORMER"].name
  default_warehouse = snowflake_warehouse.this["TRANSFORM"].name
  rsa_public_key    = var.dbt_service_user_public_key
}

resource "snowflake_grant_account_role" "dbt_svc" {
  provider  = snowflake.security
  count     = length(snowflake_service_user.dbt)
  role_name = snowflake_account_role.this["TRANSFORMER"].name
  user_name = snowflake_service_user.dbt[0].name
}
