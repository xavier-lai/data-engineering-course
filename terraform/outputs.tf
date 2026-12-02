output "dataset_ids" {
  description = "BigQuery dataset id per group index."
  value       = module.bigquery.dataset_ids
}

output "service_account_emails" {
  description = "Service account email per group index."
  value       = module.iam.group_service_account_emails
}

output "group_emails" {
  description = "Students group email per group index (expected to already exist)."
  value       = local.group_emails
}

output "artifact_registry_repos" {
  description = "Docker repository path per group index."
  value = {
    for idx, repo in module.cloud_run.repository_ids :
    idx => "${var.region}-docker.pkg.dev/${var.project_id}/${repo}"
  }
}

output "api_token_secrets" {
  description = "Secret Manager secret id (token container) per group index."
  value       = module.cloud_run.secret_ids
}
