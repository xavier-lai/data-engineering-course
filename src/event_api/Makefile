# API commands. Run from src/event_api/ (or: make -C src/event_api <target>).
-include .env
export

.PHONY: api docker-auth docker-build docker-push docker-run

# Docker / Artifact Registry. Pushes to the private teacher repo by default.
# Usage: make docker-push [REPO=group-<n>] [TAG=v2]   (gcp_project_id comes from .env)
PROJECT ?= $(or $(gcp_project_id),ai-technologies-ur2)
REGION  ?= europe-west1
REPO    ?= teacher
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
