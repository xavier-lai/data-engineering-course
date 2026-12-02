variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "billing_account_id" {
  description = "Billing account ID. null = no budget and no kill switch."
  type        = string
  default     = null
}

variable "budget_amount" {
  description = "Monthly budget for the whole project, in the billing account currency."
  type        = number
}

variable "cloud_run_budget_amount" {
  description = "Monthly budget limited to Cloud Run."
  type        = number
}

variable "budget_currency" {
  type = string
}

variable "budget_alert_emails" {
  type = list(string)
}

variable "budget_service_ids" {
  type = list(string)
}

variable "cutoff_enabled" {
  description = "Create the kill switch (topic, function)."
  type        = bool
}

variable "disable_billing_at_percent" {
  type    = number
  default = null
}

variable "delete_services_at_percent" {
  type    = number
  default = null
}

variable "cutoff_dry_run" {
  type    = bool
  default = false
}

variable "killer_service_account_email" {
  description = "Runtime service account of the kill switch function (from the iam module)."
  type        = string
  default     = null
}
