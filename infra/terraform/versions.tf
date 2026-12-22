terraform {
  required_version = ">= 1.9"

  required_providers {
    snowflake = {
      source  = "snowflakedb/snowflake"
      version = "~> 2.10"
    }
  }

  # Local state for a personal project. In a team this would be an S3 (or Terraform Cloud)
  # backend with locking; see "What I would do in production" in the README.
}
