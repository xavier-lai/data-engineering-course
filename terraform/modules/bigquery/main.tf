# One BigQuery dataset per group.
resource "google_bigquery_dataset" "group" {
  for_each = toset(var.group_indices)

  project    = var.project_id
  dataset_id = "dataset_group_${each.value}"
  location   = var.location

  delete_contents_on_destroy = var.delete_contents_on_destroy
}

# Teacher dataset (reference data, end-to-end tests). It existed before Terraform: it is imported
# by the import block in the root main.tf.
resource "google_bigquery_dataset" "teacher" {
  project    = var.project_id
  dataset_id = var.teacher_dataset_id
  location   = var.location

  delete_contents_on_destroy = var.delete_contents_on_destroy
}
