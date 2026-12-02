output "dataset_ids" {
  description = "BigQuery dataset id per group index."
  value       = { for idx, ds in google_bigquery_dataset.group : idx => ds.dataset_id }
}
