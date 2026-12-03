variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "group_emails" {
  description = "Students Google Group email per group index."
  type        = map(string)
}

variable "dataset_ids" {
  description = "BigQuery dataset id per group index."
  type        = map(string)
}

variable "repository_ids" {
  description = "Artifact Registry repository id per group index."
  type        = map(string)
}

variable "secret_ids" {
  description = "Secret Manager secret id (API token) per group index."
  type        = map(string)
}

variable "billing_account_id" {
  type    = string
  default = null
}

variable "cutoff_enabled" {
  description = "Create the budget kill switch service account and its roles."
  type        = bool
  default     = false
}

variable "disable_billing_enabled" {
  type    = bool
  default = false
}

variable "delete_services_enabled" {
  type    = bool
  default = false
}

variable "killer_source_bucket" {
  description = "Bucket holding the kill switch function source (from the budget module)."
  type        = string
  default     = null
}

variable "access_enabled" {
  description = "When false, no IAM role is granted to the student groups and group service accounts."
  type        = bool
  default     = true
}

variable "td3_enabled" {
  description = "Grant the roles needed by TD3 only (Cloud Run, Artifact Registry, Secret Manager, act-as, logs)."
  type        = bool
  default     = true
}

variable "teacher_dataset_id" {
  description = "Existing BigQuery dataset for the teacher service account."
  type        = string
}

variable "teacher_secret_id" {
  description = "Teacher API token secret id."
  type        = string
}
