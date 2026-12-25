# Tag-based masking (Enterprise edition). dbt sets the PHI tag on columns from their `meta.phi`
# value; the tag carries one masking policy per data type, so any new tagged column is masked
# with no per-column policy work. The tag has to be set before the rows are loaded: see
# dbt/macros/masked_table.sql.
#
# Who sees clear values: the CLINICIAN role, and TRANSFORMER (which must read real values to
# build the marts). The check uses CURRENT_ROLE(), not IS_ROLE_IN_SESSION(), so secondary roles
# cannot unmask a session that runs as ANALYST. Even ACCOUNTADMIN sees masked values.
#
# Attaching a policy to a tag needs APPLY MASKING POLICY on the account, so these resources use
# the ACCOUNTADMIN provider. In a larger setup this would be a dedicated policy-admin role.

locals {
  gov_schema   = "\"${local.db}\".\"GOVERNANCE\""
  phi_tag_fqn  = "${local.db}.GOVERNANCE.PHI"
  clear_roles  = "('${local.role["CLINICIAN"]}', '${local.role["TRANSFORMER"]}')"
  phi_category = "SYSTEM$GET_TAG_ON_CURRENT_COLUMN('${local.phi_tag_fqn}')"
}

resource "snowflake_masking_policy" "phi_string" {
  provider = snowflake.account
  database = local.db
  schema   = snowflake_schema.this["GOVERNANCE"].name
  name     = "PHI_STRING_MASK"
  argument {
    name = "VAL"
    type = "VARCHAR"
  }
  return_data_type = "VARCHAR"
  body             = <<-SQL
    CASE
      WHEN VAL IS NULL OR CURRENT_ROLE() IN ${local.clear_roles} THEN VAL
      ELSE CASE ${local.phi_category}
        WHEN 'record_id' THEN SHA2(VAL, 256)                 -- pseudonymous but still joinable
        WHEN 'identifier' THEN 'XXX-XX-' || RIGHT(VAL, 4)     -- SSN, licence, passport
        WHEN 'contact' THEN '***-***-' || RIGHT(VAL, 4)
        WHEN 'zip' THEN LEFT(VAL, 3) || '**'                  -- keep the first 3 digits
        ELSE '*** masked ***'                                 -- name, address and anything new
      END
    END
  SQL
  comment          = "PHI masking for text columns, chosen by the PHI tag value"
}

resource "snowflake_masking_policy" "phi_date" {
  provider = snowflake.account
  database = local.db
  schema   = snowflake_schema.this["GOVERNANCE"].name
  name     = "PHI_DATE_MASK"
  argument {
    name = "VAL"
    type = "DATE"
  }
  return_data_type = "DATE"
  body             = <<-SQL
    CASE
      WHEN VAL IS NULL OR CURRENT_ROLE() IN ${local.clear_roles} THEN VAL
      ELSE DATE_FROM_PARTS(YEAR(VAL), 1, 1)                   -- keep the year only
    END
  SQL
  comment          = "PHI masking for dates: year only"
}

resource "snowflake_masking_policy" "phi_float" {
  provider = snowflake.account
  database = local.db
  schema   = snowflake_schema.this["GOVERNANCE"].name
  name     = "PHI_FLOAT_MASK"
  argument {
    name = "VAL"
    type = "FLOAT"
  }
  return_data_type = "FLOAT"
  body             = <<-SQL
    CASE
      WHEN VAL IS NULL OR CURRENT_ROLE() IN ${local.clear_roles} THEN VAL
      ELSE ROUND(VAL, 1)                                      -- about 11 km, not a house
    END
  SQL
  comment          = "PHI masking for coordinates: one decimal place"
}

resource "snowflake_tag" "phi" {
  provider = snowflake.account
  database = local.db
  schema   = snowflake_schema.this["GOVERNANCE"].name
  name     = "PHI"
  comment  = "Protected health information category; drives tag-based masking"
  allowed_values = [
    "name", "record_id", "identifier", "dob", "contact", "address", "zip", "geo",
  ]
  masking_policies = [
    snowflake_masking_policy.phi_string.fully_qualified_name,
    snowflake_masking_policy.phi_date.fully_qualified_name,
    snowflake_masking_policy.phi_float.fully_qualified_name,
  ]
}

resource "snowflake_grant_privileges_to_account_role" "transformer_apply_tag" {
  provider          = snowflake.account
  account_role_name = snowflake_account_role.this["TRANSFORMER"].name
  privileges        = ["APPLY"]
  on_schema_object {
    object_type = "TAG"
    object_name = "\"${local.db}\".\"GOVERNANCE\".\"${snowflake_tag.phi.name}\""
  }
}
