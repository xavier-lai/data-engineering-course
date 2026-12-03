# Kill switch: global budget -> Pub/Sub -> function that cuts spending.
# See function/main.py. Its service account and roles are in the iam module.

locals {
  disable_billing_enabled = var.disable_billing_at_percent != null
  delete_services_enabled = var.delete_services_at_percent != null
  killer_function_name    = "budget-killer"
}

resource "google_pubsub_topic" "budget_alerts" {
  count = var.cutoff_enabled ? 1 : 0

  project = var.project_id
  name    = "budget-alerts"
}

data "archive_file" "killer" {
  count = var.cutoff_enabled ? 1 : 0

  type        = "zip"
  source_dir  = "${path.module}/function"
  output_path = "${path.root}/.terraform/budget_killer.zip"
}

resource "google_storage_bucket" "killer_src" {
  count = var.cutoff_enabled ? 1 : 0

  project                     = var.project_id
  name                        = "${var.project_id}-budget-killer-src"
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = true
}

resource "google_storage_bucket_object" "killer_src" {
  count = var.cutoff_enabled ? 1 : 0

  bucket = google_storage_bucket.killer_src[0].name
  name   = "src-${data.archive_file.killer[0].output_md5}.zip"
  source = data.archive_file.killer[0].output_path
}

resource "google_cloudfunctions2_function" "killer" {
  count = var.cutoff_enabled ? 1 : 0

  project  = var.project_id
  name     = local.killer_function_name
  location = var.region

  build_config {
    runtime         = "python312"
    entry_point     = "handle_budget_alert"
    service_account = "projects/${var.project_id}/serviceAccounts/${var.killer_service_account_email}"

    source {
      storage_source {
        bucket = google_storage_bucket.killer_src[0].name
        object = google_storage_bucket_object.killer_src[0].name
      }
    }
  }

  service_config {
    max_instance_count    = 1
    available_memory      = "256M"
    timeout_seconds       = 120
    service_account_email = var.killer_service_account_email

    environment_variables = {
      PROJECT_ID                 = var.project_id
      FUNCTION_NAME              = local.killer_function_name
      DISABLE_BILLING_AT_PERCENT = local.disable_billing_enabled ? tostring(var.disable_billing_at_percent) : ""
      DELETE_SERVICES_AT_PERCENT = local.delete_services_enabled ? tostring(var.delete_services_at_percent) : ""
      DRY_RUN                    = tostring(var.cutoff_dry_run)
    }
  }

  event_trigger {
    trigger_region        = var.region
    event_type            = "google.cloud.pubsub.topic.v1.messagePublished"
    pubsub_topic          = google_pubsub_topic.budget_alerts[0].id
    retry_policy          = "RETRY_POLICY_DO_NOT_RETRY"
    service_account_email = var.killer_service_account_email
  }
}
