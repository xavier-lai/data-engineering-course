variable "project_id" {
  type = string
}

variable "location" {
  description = "Location for the BigQuery datasets."
  type        = string
}

variable "group_indices" {
  description = "Group indices (\"1\", \"2\", ...)."
  type        = list(string)
}

variable "delete_contents_on_destroy" {
  description = "Allow deleting datasets that still contain tables."
  type        = bool
  default     = false
}

variable "teacher_dataset_id" {
  description = "Teacher dataset id."
  type        = string
}
