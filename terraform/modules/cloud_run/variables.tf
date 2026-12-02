variable "project_id" {
  type = string
}

variable "region" {
  description = "Region for Artifact Registry."
  type        = string
}

variable "group_indices" {
  description = "Group indices (\"1\", \"2\", ...)."
  type        = list(string)
}
