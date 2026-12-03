# API commands. Run from src/event_api/ (or: make -C src/event_api <target>).
SHELL := /bin/bash

-include .env
export

.PHONY: api docker-auth docker-build docker-push docker-run secret-update deploy

# GROUP=teacher (default) or a group number (GROUP=1). Everything below is derived from it:
#   teacher -> repo teacher,  secret teacher-api-token,  service account ur2-teacher,  service api-teacher,  dataset dataset_teacher
#   1       -> repo group-1,  secret group-1-api-token,  service account ur2-group-1,  service api-group-1,  dataset dataset_group_1
# Each value can still be overridden (REPO=, SECRET=, SA=, SERVICE=, DATASET=, TABLE=).
# The table is `events` for the teacher and `events_bandsintown` for the groups.
GROUP   ?= teacher
NAME    := $(if $(filter teacher,$(GROUP)),teacher,group-$(GROUP))
PROJECT ?= $(or $(gcp_project_id),ai-technologies-ur2)
REGION  ?= europe-west1
REPO    ?= $(NAME)
SECRET  ?= $(NAME)-api-token
SA      ?= ur2-$(NAME)
SERVICE ?= api-$(NAME)
DATASET ?= $(if $(filter teacher,$(GROUP)),dataset_teacher,dataset_group_$(GROUP))
TABLE   ?= $(if $(filter teacher,$(GROUP)),events,events_bandsintown)
TAG     ?= v1
IMAGE    = $(REGION)-docker.pkg.dev/$(PROJECT)/$(REPO)/events-api:$(TAG)

# Run the API locally, with auto-reload.
api:
	uv run fastapi dev app/main.py

# Once: let docker log in to Artifact Registry with your gcloud identity.
docker-auth:
	gcloud auth configure-docker $(REGION)-docker.pkg.dev

# Cloud Run only runs linux/amd64 images, even if you build on an Apple Silicon Mac.
docker-build:
	docker build --platform linux/amd64 -t $(IMAGE) .

docker-push: docker-build
	docker push $(IMAGE)

# Run the image locally with .env (the key file, if any, is mounted read-only).
docker-run:
	docker run --rm -p 8080:8080 --env-file .env \
		$(if $(service_account_fp),-v $(abspath $(service_account_fp)):/key.json:ro -e service_account_fp=/key.json,-e service_account_fp=) \
		$(IMAGE)

# Add a new version to a Secret Manager secret. The value is typed hidden (not in the shell
# history). Running Cloud Run revisions keep the old version: redeploy to use the new one.
secret-update:
	@read -s -p "New value for $(SECRET): " value; echo; \
	printf '%s' "$$value" | gcloud secrets versions add $(SECRET) --project $(PROJECT) --data-file=-

# Deploy the pushed image on Cloud Run, as the group service account, with the smallest setup.
# CPU < 1 requires concurrency 1. Scales to zero, one instance at most. Public URL: the API is
# protected by its token. Usage: make deploy [GROUP=<n>]
CPU    ?= 0.5
MEMORY ?= 512Mi

deploy:
	gcloud run deploy $(SERVICE) \
		--project $(PROJECT) --region $(REGION) \
		--image $(IMAGE) \
		--service-account $(SA)@$(PROJECT).iam.gserviceaccount.com \
		--set-secrets accepted_token=$(SECRET):latest \
		--set-env-vars gcp_project_id=$(PROJECT),bq_dataset_name=$(DATASET),bq_table_name=$(TABLE) \
		--cpu $(CPU) --memory $(MEMORY) --concurrency 1 \
		--min-instances 0 --max-instances 1 \
		--allow-unauthenticated --quiet
