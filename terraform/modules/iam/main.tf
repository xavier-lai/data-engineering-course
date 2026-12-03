locals {
  group_indices = keys(var.group_emails)

  # Everything granted to student groups / group service accounts goes through these maps:
  # access_enabled = false empties them, which removes all the bindings.
  access_group_emails     = var.access_enabled ? var.group_emails : {}
  access_dataset_ids      = var.access_enabled ? var.dataset_ids : {}
  access_service_accounts = var.access_enabled ? google_service_account.group : {}

  # Roles needed by TD3 only (Cloud Run, Artifact Registry, Secret Manager, act-as, logs).
  td3_enabled          = var.access_enabled && var.td3_enabled
  td3_service_accounts = local.td3_enabled ? google_service_account.group : {}
  td3_repository_ids   = local.td3_enabled ? var.repository_ids : {}
  td3_secret_ids       = local.td3_enabled ? var.secret_ids : {}

  killer_project_roles = toset(concat(
    [
      "roles/run.invoker",
      "roles/eventarc.eventReceiver",
      "roles/cloudbuild.builds.builder",
      "roles/artifactregistry.writer",
      "roles/logging.logWriter",
    ],
    var.delete_services_enabled ? ["roles/run.developer"] : [],
    var.disable_billing_enabled ? ["roles/billing.projectManager"] : [],
  ))
}

# ---------------------------------------------------------------- group service accounts

# One service account per group, used by the group to own/run jobs against its own dataset.
resource "google_service_account" "group" {
  for_each = toset(local.group_indices)

  project      = var.project_id
  account_id   = "ur2-group-${each.value}"
  display_name = "UR2 group ${each.value} service account"
}

# Service account: can execute BigQuery jobs (project-level requirement).
resource "google_project_iam_member" "sa_job_user" {
  for_each = local.access_service_accounts

  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${each.value.email}"
}

# ---------------------------------------------------------------- students groups (project)

# Students group: can execute BigQuery jobs (project-level requirement).
resource "google_project_iam_member" "group_job_user" {
  for_each = local.access_group_emails

  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "group:${each.value}"
}

# Students group: can browse project/resource metadata.
resource "google_project_iam_member" "group_browser" {
  for_each = local.access_group_emails

  project = var.project_id
  role    = "roles/browser"
  member  = "group:${each.value}"
}

# Students group: project-level roles needed to deploy and debug on Cloud Run.
# run.admin (not run.developer) is needed for --allow-unauthenticated (setIamPolicy).
# It is project-wide: groups could edit each other's services, so use a naming convention.
resource "google_project_iam_member" "group_run" {
  for_each = {
    for pair in setproduct(local.group_indices, [
      "roles/run.admin",
      "roles/serviceusage.serviceUsageConsumer",
      "roles/logging.viewer",
    ]) : "${pair[0]}-${pair[1]}" => { idx = pair[0], role = pair[1] } if local.td3_enabled
  }

  project = var.project_id
  role    = each.value.role
  member  = "group:${var.group_emails[each.value.idx]}"
}

# Students group: may run Cloud Run services as its own service account only.
# Without this on other SAs, a group cannot deploy as another group or as the default compute SA.
resource "google_service_account_iam_member" "group_act_as" {
  for_each = local.td3_service_accounts

  service_account_id = each.value.name
  role               = "roles/iam.serviceAccountUser"
  member             = "group:${var.group_emails[each.key]}"
}

# ---------------------------------------------------------------- BigQuery datasets

# Service account: owns (and therefore can view) only its own group's dataset.
resource "google_bigquery_dataset_iam_member" "sa_owner" {
  for_each = local.access_dataset_ids

  project    = var.project_id
  dataset_id = each.value
  role       = "roles/bigquery.dataOwner"
  member     = "serviceAccount:${google_service_account.group[each.key].email}"
}

# Students group: can view tables/metadata in their own group's dataset only (no ownership).
resource "google_bigquery_dataset_iam_member" "group_viewer" {
  for_each = local.access_dataset_ids

  project    = var.project_id
  dataset_id = each.value
  role       = "roles/bigquery.dataViewer"
  member     = "group:${var.group_emails[each.key]}"
}

# ---------------------------------------------------------------- Artifact Registry

# Students group: push/pull images in its own repository only.
resource "google_artifact_registry_repository_iam_member" "group_writer" {
  for_each = local.td3_repository_ids

  project    = var.project_id
  location   = var.region
  repository = each.value
  role       = "roles/artifactregistry.writer"
  member     = "group:${var.group_emails[each.key]}"
}

# The console lists repositories with a project-level permission. artifactregistry.reader at
# project level would give access to the content of ALL repositories (teacher included), so this
# custom role only allows listing them: names, never images. Images stay readable on the
# group's own repository only.
resource "google_project_iam_custom_role" "artifact_registry_lister" {
  project     = var.project_id
  role_id     = "artifactRegistryLister"
  title       = "Artifact Registry repository lister"
  description = "List Artifact Registry repositories (names only, no access to images)."
  permissions = ["artifactregistry.repositories.list"]
}

resource "google_project_iam_member" "group_registry_lister" {
  for_each = local.td3_enabled ? var.group_emails : {}

  project = var.project_id
  role    = google_project_iam_custom_role.artifact_registry_lister.name
  member  = "group:${each.value}"
}

# ---------------------------------------------------------------- Secret Manager

# Students group: can add a version to its own secret (cannot read it back).
resource "google_secret_manager_secret_iam_member" "group_version_adder" {
  for_each = local.td3_secret_ids

  project   = var.project_id
  secret_id = each.value
  role      = "roles/secretmanager.secretVersionAdder"
  member    = "group:${var.group_emails[each.key]}"
}

# Students group: can see its own secret and read its value (the token they chose).
resource "google_secret_manager_secret_iam_member" "group_secret_viewer" {
  for_each = local.td3_secret_ids

  project   = var.project_id
  secret_id = each.value
  role      = "roles/secretmanager.viewer"
  member    = "group:${var.group_emails[each.key]}"
}

resource "google_secret_manager_secret_iam_member" "group_secret_accessor" {
  for_each = local.td3_secret_ids

  project   = var.project_id
  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "group:${var.group_emails[each.key]}"
}

# The console lists secrets with a project-level permission: without it the Secret Manager page
# is empty. This shows the NAMES and metadata of all secrets (teacher-api-token included), never
# their values: values stay readable on the group's own secret only.
resource "google_project_iam_member" "group_secret_lister" {
  for_each = local.td3_enabled ? var.group_emails : {}

  project = var.project_id
  role    = "roles/secretmanager.viewer"
  member  = "group:${each.value}"
}

# Group service account (the Cloud Run runtime identity): can read its own secret only.
resource "google_secret_manager_secret_iam_member" "sa_accessor" {
  for_each = local.td3_secret_ids

  project   = var.project_id
  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.group[each.key].email}"
}

# ---------------------------------------------------------------- teacher (end-to-end tests)

# Same rights as a group service account, but on the teacher dataset and teacher secret only.
# Not affected by enable_group_access / enable_td3: it is not a student identity.
resource "google_service_account" "teacher" {
  project      = var.project_id
  account_id   = "ur2-teacher"
  display_name = "UR2 teacher service account"
}

resource "google_project_iam_member" "teacher_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.teacher.email}"
}

resource "google_bigquery_dataset_iam_member" "teacher_owner" {
  project    = var.project_id
  dataset_id = var.teacher_dataset_id
  role       = "roles/bigquery.dataOwner"
  member     = "serviceAccount:${google_service_account.teacher.email}"
}

resource "google_secret_manager_secret_iam_member" "teacher_accessor" {
  project   = var.project_id
  secret_id = var.teacher_secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.teacher.email}"
}

# ---------------------------------------------------------------- budget kill switch

resource "google_service_account" "budget_killer" {
  count = var.cutoff_enabled ? 1 : 0

  project      = var.project_id
  account_id   = "budget-killer"
  display_name = "Budget kill switch"
}

resource "google_project_iam_member" "budget_killer" {
  for_each = var.cutoff_enabled ? local.killer_project_roles : toset([])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.budget_killer[0].email}"
}

# Needed to unlink the project from the billing account. This role is broad
# (administers the whole billing account): this SA must stay dedicated to this function.
resource "google_billing_account_iam_member" "budget_killer" {
  count = var.cutoff_enabled && var.disable_billing_enabled ? 1 : 0

  billing_account_id = var.billing_account_id
  role               = "roles/billing.admin"
  member             = "serviceAccount:${google_service_account.budget_killer[0].email}"
}

resource "google_storage_bucket_iam_member" "budget_killer_src_reader" {
  count = var.cutoff_enabled ? 1 : 0

  bucket = var.killer_source_bucket
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.budget_killer[0].email}"
}
