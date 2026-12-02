output "group_service_account_emails" {
  description = "Service account email per group index."
  value       = { for idx, sa in google_service_account.group : idx => sa.email }
}

# Only available once all kill switch bindings exist, so the function waits for them.
output "killer_service_account_email" {
  description = "Budget kill switch service account email (null when disabled)."
  value       = try(google_service_account.budget_killer[0].email, null)

  depends_on = [
    google_project_iam_member.budget_killer,
    google_billing_account_iam_member.budget_killer,
    google_storage_bucket_iam_member.budget_killer_src_reader,
  ]
}

output "teacher_service_account_email" {
  description = "Teacher service account email."
  value       = google_service_account.teacher.email
}
