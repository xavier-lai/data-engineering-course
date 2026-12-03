# Terraform — UR2 course infrastructure

GCP project `ai-technologies-ur2`. One set of resources per student group (`<n>` = 1, 2, ...).
All commands below run from this `terraform/` directory.

## What it creates

| Course part | Resources per group | Roles granted |
|---|---|---|
| TD1 / TD2 (BigQuery) | dataset `dataset_group_<n>`, service account `ur2-group-<n>` | group: `bigquery.jobUser`, `browser`, `bigquery.dataViewer` on its dataset. Service account: `bigquery.jobUser`, `bigquery.dataOwner` on its dataset |
| TD3 (Docker + Cloud Run) | Artifact Registry repo `group-<n>`, empty secret `group-<n>-api-token` | group: `run.admin`, `serviceusage.serviceUsageConsumer`, `logging.viewer`, push on its repo (custom role `artifactRegistryLister` on the project so the console lists repos: names only), view / read / add a version to its secret (`secretmanager.viewer` on all secrets for the console list: names only), `serviceAccountUser` on its service account. Service account: read its secret |
| Teacher (end-to-end tests) | Artifact Registry repo `teacher`, empty secret `teacher-api-token` (no role for students: owners only), service account `ur2-teacher` | service account: `bigquery.jobUser`, `bigquery.dataOwner` on `dataset_teacher` (also managed here), read `teacher-api-token` |
| Cost safety | budgets (whole project 5, Cloud Run 2), kill switch | see [Cost safety](#cost-safety) |

TD3 roles are **off by default**. Terraform does not create service account keys.

## Yearly runbook

### 1. Once per machine / project

- Tools: `terraform`, `gcloud`, `make`. Log in: `gcloud auth application-default login`.
- Enable the Service Usage API once by hand (Terraform needs it to enable the others):
  `gcloud services enable serviceusage.googleapis.com --project ai-technologies-ur2`
- Create the Google Groups **by hand** at groups.google.com, named
  `ur2-students-group-<n>@googlegroups.com`. They are consumer groups: no API or Terraform can
  create them (the project has no organization).

### 2. Start of the year (TD1 / TD2)

```bash
cp terraform.tfvars.example terraform.tfvars   # first time only: set group_count, billing_account_id, budget_alert_emails
terraform init
make plan      # read it: nothing should be destroyed on a fresh year
make apply
```

Then add the students to their Google Groups.

### 3. TD3 day

```bash
make enable-td3
```

Use `make enable-td3` for every apply while TD3 runs: a plain `make apply` turns TD3 roles off
again (or set `enable_td3 = true` in `terraform.tfvars` for the whole period).

### 4. After TD3

```bash
make disable-td3       # remove the TD3 roles
make clean-cloud-run   # delete the services students deployed (asks first)
```

### Teacher secret

```bash
printf 'my-token' | gcloud secrets versions add teacher-api-token --data-file=- --project ai-technologies-ur2
```

### 5. End of the course

```bash
make destroy
```

Asks before deleting students' Cloud Run services, then deletes everything Terraform manages,
**student data included** (datasets and tables, repos and images, secrets, service accounts,
IAM, budgets, kill switch; this includes the `teacher` repo, its images, `teacher-api-token` and the `dataset_teacher` table). Kept: enabled APIs, the Terraform state bucket.

### Emergency

```bash
make cut-access        # remove ALL roles of student groups and service accounts
make restore-access    # give them back
```

Accounts, datasets, repos and secrets stay. Services already deployed keep running (without
BigQuery access): remove them with `make clean-cloud-run`.

## Commands

| Command | Effect |
|---|---|
| `make plan` / `make apply` | Normal run. TD3 roles follow `enable_td3` (default off). |
| `make enable-td3` / `make disable-td3` | Grant / remove the TD3 roles. |
| `make cut-access` / `make restore-access` | Remove / grant ALL student roles. |
| `make clean-cloud-run` | Delete every Cloud Run service of the project except `budget-killer`, in all regions. |
| `make destroy` | End of course: everything above, then `terraform destroy`. |

`-var` is used by the make targets: it lasts for that run only.

## Variables

Set them in `terraform.tfvars` (gitignored) or as `TF_VAR_<name>`.

| Variable | Default | Role |
|---|---|---|
| `group_count` | 6 | Number of groups. **Never lower it to remove groups**: it deletes their datasets. |
| `enable_td3` | `false` | TD3 roles (prefer `make enable-td3`). |
| `enable_group_access` | `true` | `false` removes ALL student roles (prefer `make cut-access`). |
| `billing_account_id` | `null` | Required for budgets and kill switch. Without it neither exists. |
| `budget_alert_emails` | `[]` | Who gets budget alerts. |
| `budget_amount` / `cloud_run_budget_amount` | 5 / 2 | Monthly budgets, in `budget_currency` (EUR). |
| `disable_billing_at_percent` | 100 | Kill switch: unlink billing at this % of the global budget. `null` disables. |
| `delete_services_at_percent` | off | Optional softer step: delete Cloud Run services at this %. |
| `cutoff_dry_run` | `false` | Kill switch logs only. |
| `delete_data_on_destroy` | `false` | Set by `make destroy` only. |

## Cost safety

- Alerts at 50%, 75%, 100% of the budgets (email). They only notify, and billing data is
  delayed by hours.
- **Kill switch**: the global budget publishes to Pub/Sub and a function (`budget-killer`) unlinks
  the billing account at `disable_billing_at_percent`. This stops **every** paid resource,
  BigQuery included. Recover: re-link billing in the console (Billing > Account management).
- Its service account has `roles/billing.admin` on the billing account: keep it dedicated.
- The unlink path cannot be tested without really disabling billing: test on a throwaway project.
- CPU/memory limits cannot be enforced (no organization, so no Org Policy): they are set by the
  flags given in TD3 (`--cpu`, `--memory`, `--max-instances`).
- Check the Cloud Run billing service ID (`budget_service_ids`) before the first apply.

## Good to know

- `run.admin` is project-wide (needed for `--allow-unauthenticated`): a group can edit another
  group's services. Students run their service with their own service account only (they have
  `serviceAccountUser` on it alone).
- Students' Cloud Run services are not in the Terraform state: `terraform destroy` alone leaves
  them running. Use `make destroy`.
- After changing providers, run `terraform init` and commit `.terraform.lock.hcl`.

## Layout

The root only holds `providers.tf`, `main.tf` (API enablement, module calls), `variables.tf` and
`outputs.tf`. One module per service:

| Module | Content |
|---|---|
| `modules/bigquery` | one dataset per group |
| `modules/cloud_run` | Artifact Registry repo and token secret per group |
| `modules/iam` | **all** service accounts and IAM bindings |
| `modules/budget` | budgets, kill switch (Pub/Sub + function in `function/`) |

`scripts/` holds the helper used by `make clean-cloud-run`.
