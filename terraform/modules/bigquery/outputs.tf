output "dataset_ids" {
  description = "BigQuery dataset id per group index."
  value       = { for idx, ds in google_bigquery_dataset.group : idx => ds.dataset_id }
}

output "teacher_dataset_id" {
  description = "Teacher BigQuery dataset id."
  value       = google_bigquery_dataset.teacher.dataset_id
}
