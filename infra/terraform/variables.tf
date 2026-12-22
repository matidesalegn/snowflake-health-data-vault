variable "prefix" {
  description = "Prefix for every account-level object (roles, warehouses, monitor)."
  type        = string
  default     = "HV"
}

variable "database_name" {
  type    = string
  default = "HEALTH_VAULT"
}

variable "warehouse_size" {
  description = "One size for all three warehouses. XSMALL bills 1 credit per running hour."
  type        = string
  default     = "XSMALL"
}

variable "auto_suspend_seconds" {
  type    = number
  default = 60
}

variable "monthly_credit_quota" {
  description = "Resource monitor quota for the project's warehouses, in credits per month."
  type        = number
  default     = 20
}

variable "dbt_service_user_public_key" {
  description = "RSA public key (PEM body, no header lines) for the dbt service user. Empty = no service user."
  type        = string
  default     = ""
  sensitive   = true
}

variable "human_users" {
  description = "Existing Snowflake users to grant the analyst and clinician roles to, for the masking demo."
  type        = list(string)
  default     = []
}
