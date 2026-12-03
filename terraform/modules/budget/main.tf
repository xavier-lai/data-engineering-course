# Budget alerts: Cloud Run only, and whole project. They notify only, they do NOT stop spending
# (the kill switch in killer.tf does). Disabled unless billing_account_id is set.

data "google_project" "this" {
  project_id = var.project_id
}

resource "google_monitoring_notification_channel" "budget_email" {
  for_each = var.billing_account_id == null ? toset([]) : toset(var.budget_alert_emails)

  project      = var.project_id
  display_name = "Budget alert ${each.value}"
  type         = "email"

  labels = {
    email_address = each.value
  }
}

resource "google_billing_budget" "cloud_run" {
  count = var.billing_account_id == null ? 0 : 1

  billing_account = var.billing_account_id
  display_name    = "UR2 - Cloud Run"

  budget_filter {
    projects        = ["projects/${data.google_project.this.number}"]
    services        = var.budget_service_ids
    calendar_period = "MONTH"
  }

  amount {
    specified_amount {
      currency_code = var.budget_currency
      units         = tostring(var.cloud_run_budget_amount)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }
  threshold_rules {
    threshold_percent = 0.75
  }
  threshold_rules {
    threshold_percent = 1.0
  }

  all_updates_rule {
    monitoring_notification_channels = [for c in google_monitoring_notification_channel.budget_email : c.id]
    disable_default_iam_recipients   = false
  }
}

# Global budget: whole project (BigQuery, Artifact Registry, Secret Manager, ...).
resource "google_billing_budget" "global" {
  count = var.billing_account_id == null ? 0 : 1

  billing_account = var.billing_account_id
  display_name    = "UR2 - Global"

  budget_filter {
    projects        = ["projects/${data.google_project.this.number}"]
    calendar_period = "MONTH"
  }

  amount {
    specified_amount {
      currency_code = var.budget_currency
      units         = tostring(var.budget_amount)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }
  threshold_rules {
    threshold_percent = 0.75
  }
  threshold_rules {
    threshold_percent = 1.0
  }

  all_updates_rule {
    monitoring_notification_channels = [for c in google_monitoring_notification_channel.budget_email : c.id]
    disable_default_iam_recipients   = false
    pubsub_topic                     = var.cutoff_enabled ? google_pubsub_topic.budget_alerts[0].id : null
  }
}
