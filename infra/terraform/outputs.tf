output "database" {
  value = snowflake_database.vault.name
}

output "warehouses" {
  value = { for k, w in snowflake_warehouse.this : k => w.name }
}

output "roles" {
  value = { for k, r in snowflake_account_role.this : k => r.name }
}

output "phi_tag" {
  value = snowflake_tag.phi.fully_qualified_name
}

output "dbt_service_user" {
  value = try(snowflake_service_user.dbt[0].name, null)
}
