# A warehouse-level monitor: the three project warehouses share one monthly quota.
# 75% sends a notification, 90% suspends after running queries finish, 100% kills them.
resource "snowflake_resource_monitor" "project" {
  provider = snowflake.account

  name                      = "${var.prefix}_MONITOR"
  credit_quota              = var.monthly_credit_quota
  frequency                 = "MONTHLY"
  start_timestamp           = "IMMEDIATELY"
  notify_triggers           = [50, 75]
  suspend_trigger           = 90
  suspend_immediate_trigger = 100
}
