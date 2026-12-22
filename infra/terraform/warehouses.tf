locals {
  warehouses = {
    LOAD      = "COPY INTO from the landing stage"
    TRANSFORM = "dbt builds, snapshots, dynamic table refresh"
    ANALYTICS = "Analyst and clinician queries on the marts"
  }
}

resource "snowflake_warehouse" "this" {
  for_each = local.warehouses

  name                                = "${var.prefix}_${each.key}_WH"
  comment                             = each.value
  warehouse_type                      = "STANDARD" # new accounts may default to ADAPTIVE
  warehouse_size                      = var.warehouse_size
  auto_suspend                        = var.auto_suspend_seconds
  auto_resume                         = "true"
  initially_suspended                 = true
  max_cluster_count                   = 1
  statement_timeout_in_seconds        = 1800
  statement_queued_timeout_in_seconds = 600
  resource_monitor                    = snowflake_resource_monitor.project.fully_qualified_name
}
