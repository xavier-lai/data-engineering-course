variable "project_id" {
  description = "GCP project to provision resources in. Override with TF_VAR_project_id."
  type        = string
  default     = "ai-technologies-ur2"
}

variable "dataset_location" {
  description = "Location for the BigQuery datasets."
  type        = string
  default     = "europe-west1"
}

variable "group_count" {
  description = "Number of student groups to provision (dataset + service account + IAM per group). Override with TF_VAR_group_count."
  type        = number
  default     = 6

  validation {
    condition     = var.group_count > 0
    error_message = "group_count must be greater than 0."
  }
}

variable "group_domain" {
  description = <<-EOT
    Domain used to build each group's email: ur2-students-group-<idx>@<group_domain>.
    Defaults to googlegroups.com because these are plain consumer Google Groups
    (created manually at groups.google.com), not Cloud Identity/Workspace groups.
  EOT
  type        = string
  default     = "googlegroups.com"
}

variable "region" {
  description = "Region for Cloud Run and Artifact Registry."
  type        = string
  default     = "europe-west1"
}

variable "billing_account_id" {
  description = "Billing account ID (XXXXXX-XXXXXX-XXXXXX) used for the Cloud Run budget alert. Leave null to skip the budget."
  type        = string
  default     = null
}

variable "budget_amount" {
  description = "Monthly budget for the whole project (all services), in the billing account currency."
  type        = number
  default     = 5
}

variable "cloud_run_budget_amount" {
  description = "Monthly budget limited to Cloud Run, in the billing account currency."
  type        = number
  default     = 2
}

variable "budget_currency" {
  description = "Billing account currency. Must match the billing account."
  type        = string
  default     = "EUR"
}

variable "budget_alert_emails" {
  description = "Emails notified when budget thresholds are reached."
  type        = list(string)
  default     = []
}

variable "budget_service_ids" {
  description = "Billing service IDs the budget is limited to. Default: Cloud Run. Set to [] for the whole project."
  type        = list(string)
  default     = ["services/152E-C115-5142"] # Cloud Run
}

variable "enable_budget_cutoff" {
  description = "Wire the global budget to a function that cuts spending when thresholds are reached. Needs billing_account_id."
  type        = bool
  default     = true
}

variable "disable_billing_at_percent" {
  description = "Unlink billing from the project when the global budget reaches this percent. null disables. WARNING: stops every paid resource, BigQuery included."
  type        = number
  default     = 100
}

variable "delete_services_at_percent" {
  description = "Delete all Cloud Run services of the project when the global budget reaches this percent. null disables (default)."
  type        = number
  default     = 75
}

variable "cutoff_dry_run" {
  description = "Log what the function would do without doing it."
  type        = bool
  default     = false
}

variable "enable_group_access" {
  description = <<-EOT
    Kill switch for IAM: set to false to remove every IAM role granted to the student groups
    and to the group service accounts (the accounts, datasets, repos and secrets are kept).
    Restore with true. Does not touch the budget kill switch service account.
  EOT
  type        = bool
  default     = true
}

variable "delete_data_on_destroy" {
  description = <<-EOT
    When true, BigQuery datasets are deleted even if they contain tables. Keep false day to day
    (lowering group_count would otherwise silently delete student data). It must be applied
    BEFORE terraform destroy: use `make destroy`.
  EOT
  type        = bool
  default     = false
}

variable "enable_td3" {
  description = <<-EOT
    Grant the IAM roles needed by TD3 only (Cloud Run, Artifact Registry push, Secret Manager,
    act-as on the group service account, logs). Disabled by default: students cannot deploy
    anything on Cloud Run. Enable explicitly with `make enable-td3`. TD1/TD2 roles (BigQuery) are unaffected.
  EOT
  type        = bool
  default     = false
}

variable "teacher_dataset_id" {
  description = "Teacher BigQuery dataset (reference data, end-to-end tests). It already exists: it is imported."
  type        = string
  default     = "dataset_teacher"
}
