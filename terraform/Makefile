# Day-to-day operations. Run from this directory.
PROJECT ?= ai-technologies-ur2

.PHONY: plan apply cut-access restore-access disable-td3 enable-td3 clean-cloud-run destroy

plan:
	terraform plan

apply:
	terraform apply

# Remove every IAM role of student groups and group service accounts (nothing else is deleted).
cut-access:
	terraform apply -var enable_group_access=false

# Grant them back.
restore-access:
	terraform apply

# Services managed by Terraform, never deleted by clean-cloud-run (the budget kill switch function).
KEEP ?= budget-killer

# TD3 IAM roles (Cloud Run, Artifact Registry, Secret Manager...) are OFF by default.
# The -var applies to this run only: a later plain `terraform apply` / `make apply` turns TD3 off
# again. To keep it on for the whole course, run `make enable-td3` for every apply
# (or set enable_td3 = true in terraform.tfvars).
enable-td3:
	terraform apply -var enable_td3=true

disable-td3:
	terraform apply -var enable_td3=false

# Delete every Cloud Run service of the project, in all regions, except the ones in KEEP.
# Students can name and place their services as they want, and they are NOT in the Terraform
# state, so terraform destroy would leave them running.
clean-cloud-run:
	@services=$$(gcloud run services list --project $(PROJECT) --format=json | python3 -I scripts/student_cloud_run_services.py $(KEEP)); \
	if [ -z "$$services" ]; then echo "No student Cloud Run service to delete."; exit 0; fi; \
	echo "Cloud Run services to delete (name region):"; echo "$$services"; \
	read -p "Delete them? [y/N] " a; [ "$$a" = "y" ] || { echo "Aborted."; exit 1; }; \
	echo "$$services" | while read n r; do gcloud run services delete $$n --project $(PROJECT) --region $$r --quiet; done

# End of course: delete everything Terraform manages, student data included.
# 1) all students' services  2) allow datasets with tables to be deleted (must be applied first)  3) destroy
destroy: clean-cloud-run
	terraform apply -var delete_data_on_destroy=true
	terraform destroy
