output "repository_ids" {
  description = "Artifact Registry repository id per group index."
  value       = { for idx, r in google_artifact_registry_repository.group : idx => r.repository_id }
}

output "secret_ids" {
  description = "Secret Manager secret id (API token container) per group index."
  value       = { for idx, s in google_secret_manager_secret.api_token : idx => s.secret_id }
}

output "teacher_repository_id" {
  description = "Private teacher Artifact Registry repository id."
  value       = google_artifact_registry_repository.teacher.repository_id
}

output "teacher_secret_id" {
  description = "Private teacher API token secret id."
  value       = google_secret_manager_secret.teacher_api_token.secret_id
}
