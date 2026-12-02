locals {
  group_indices = [for i in range(var.group_count) : tostring(i + 1)]

  group_emails = {
    for idx in local.group_indices :
    idx => "ur2-students-group-${idx}@${var.group_domain}"
  }

  disable_billing_enabled = var.disable_billing_at_percent != null
  delete_services_enabled = var.delete_services_at_percent != null

  # The kill switch needs a billing account and at least one action.
  cutoff_enabled = (
    var.billing_account_id != null &&
    var.enable_budget_cutoff &&
    (local.disable_billing_enabled || local.delete_services_enabled)
  )
}

resource "google_project_service" "apis" {
  for_each = toset([
    "bigquery.googleapis.com",
    "iam.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "serviceusage.googleapis.com",
    "run.googleapis.com",
    "artifactregistry.googleapis.com",
    "secretmanager.googleapis.com",
    "billingbudgets.googleapis.com",
    "monitoring.googleapis.com",
    "pubsub.googleapis.com",
    "cloudfunctions.googleapis.com",
    "cloudbuild.googleapis.com",
    "eventarc.googleapis.com",
    "cloudbilling.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# ------------------------------------------------------------------ modules (one per service)

module "bigquery" {
  source = "./modules/bigquery"

  project_id    = var.project_id
  location      = var.dataset_location
  group_indices = local.group_indices

  teacher_dataset_id         = var.teacher_dataset_id
  delete_contents_on_destroy = var.delete_data_on_destroy

  depends_on = [google_project_service.apis]
}

module "cloud_run" {
  source = "./modules/cloud_run"

  project_id    = var.project_id
  region        = var.region
  group_indices = local.group_indices

  depends_on = [google_project_service.apis]
}

# All IAM bindings and service accounts.
module "iam" {
  source = "./modules/iam"

  project_id     = var.project_id
  region         = var.region
  group_emails   = local.group_emails
  dataset_ids    = module.bigquery.dataset_ids
  repository_ids = module.cloud_run.repository_ids
  secret_ids     = module.cloud_run.secret_ids
  access_enabled = var.enable_group_access
  td3_enabled    = var.enable_td3

  teacher_dataset_id = module.bigquery.teacher_dataset_id
  teacher_secret_id  = module.cloud_run.teacher_secret_id

  billing_account_id      = var.billing_account_id
  cutoff_enabled          = local.cutoff_enabled
  disable_billing_enabled = local.disable_billing_enabled
  delete_services_enabled = local.delete_services_enabled
  killer_source_bucket    = module.budget.killer_source_bucket_name

  depends_on = [google_project_service.apis]
}

# Budget alerts and kill switch.
module "budget" {
  source = "./modules/budget"

  project_id = var.project_id
  region     = var.region

  billing_account_id      = var.billing_account_id
  budget_amount           = var.budget_amount
  cloud_run_budget_amount = var.cloud_run_budget_amount
  budget_currency         = var.budget_currency
  budget_alert_emails     = var.budget_alert_emails
  budget_service_ids      = var.budget_service_ids

  cutoff_enabled               = local.cutoff_enabled
  disable_billing_at_percent   = var.disable_billing_at_percent
  delete_services_at_percent   = var.delete_services_at_percent
  cutoff_dry_run               = var.cutoff_dry_run
  killer_service_account_email = module.iam.killer_service_account_email

  depends_on = [google_project_service.apis]
}

# dataset_teacher was created by hand before Terraform: adopt it, do not recreate it.
# Safe to delete once applied.
import {
  to = module.bigquery.google_bigquery_dataset.teacher
  id = "projects/${var.project_id}/datasets/${var.teacher_dataset_id}"
}
