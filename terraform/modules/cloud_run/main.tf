# Per-group building blocks for TD3 (Docker + Cloud Run).
# Students build in Cloud Shell, push to their own Artifact Registry repo,
# and deploy to Cloud Run running as their group service account.
# All IAM bindings live in the iam module.

# One Docker repository per group, with cleanup so storage stays negligible.
resource "google_artifact_registry_repository" "group" {
  for_each = toset(var.group_indices)

  project       = var.project_id
  location      = var.region
  repository_id = "group-${each.value}"
  format        = "DOCKER"
  description   = "Docker images of group ${each.value}"

  cleanup_policies {
    id     = "delete-old-images"
    action = "DELETE"
    condition {
      older_than = "2592000s" # 30 days
    }
  }

  cleanup_policies {
    id     = "keep-last-3"
    action = "KEEP"
    most_recent_versions {
      keep_count = 3
    }
  }
}

# One secret container per group for the API token. Terraform creates NO version:
# students add the value themselves, so it never lands in git or Terraform state.
resource "google_secret_manager_secret" "api_token" {
  for_each = toset(var.group_indices)

  project   = var.project_id
  secret_id = "group-${each.value}-api-token"

  replication {
    auto {}
  }
}
