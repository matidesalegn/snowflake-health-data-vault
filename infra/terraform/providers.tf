# Authentication comes from the environment, never from this repository:
#   SNOWFLAKE_ORGANIZATION_NAME, SNOWFLAKE_ACCOUNT_NAME (or SNOWFLAKE_ACCOUNT for a locator),
#   SNOWFLAKE_USER, SNOWFLAKE_AUTHENTICATOR=SNOWFLAKE_JWT, SNOWFLAKE_PRIVATE_KEY (PEM text).
# The Terraform user needs SYSADMIN (objects) and SECURITYADMIN (roles, grants, policies);
# resource monitors need ACCOUNTADMIN, so they use the aliased provider below.

provider "snowflake" {
  role = "SYSADMIN"
  preview_features_enabled = [
    "snowflake_stage_resource",
    "snowflake_file_format_resource",
  ]
}

provider "snowflake" {
  alias = "security"
  role  = "SECURITYADMIN"
}

provider "snowflake" {
  alias = "account"
  role  = "ACCOUNTADMIN"
}
