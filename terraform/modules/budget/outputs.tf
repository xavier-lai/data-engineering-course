output "killer_source_bucket_name" {
  description = "Bucket holding the kill switch function source (null when disabled)."
  value       = try(google_storage_bucket.killer_src[0].name, null)
}
