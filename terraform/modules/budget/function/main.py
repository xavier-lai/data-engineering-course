"""Budget kill switch, triggered by Cloud Billing budget notifications (Pub/Sub).

- cost >= DISABLE_BILLING_AT_PERCENT of the budget (optional): unlink the billing account
  from the project. This stops every paid resource of the project.
- cost >= DELETE_SERVICES_AT_PERCENT (optional): delete every Cloud Run service of the
  project (except this function itself). Softer: leaves BigQuery untouched.
"""

import base64
import json
import logging
import os

import functions_framework
from google.cloud import billing_v1, run_v2

PROJECT_ID = os.environ["PROJECT_ID"]
OWN_SERVICE_NAME = os.environ["FUNCTION_NAME"]
DELETE_AT = os.environ.get("DELETE_SERVICES_AT_PERCENT") or None
DISABLE_AT = os.environ.get("DISABLE_BILLING_AT_PERCENT") or None
DRY_RUN = os.environ.get("DRY_RUN", "false").lower() == "true"

logging.basicConfig(level=logging.INFO)


def delete_cloud_run_services() -> None:
    client = run_v2.ServicesClient()
    for service in client.list_services(parent=f"projects/{PROJECT_ID}/locations/-"):
        if service.name.rsplit("/", 1)[-1] == OWN_SERVICE_NAME:
            continue
        if DRY_RUN:
            logging.warning("DRY RUN: would delete Cloud Run service %s", service.name)
            continue
        logging.warning("Deleting Cloud Run service %s", service.name)
        client.delete_service(name=service.name)


def disable_billing() -> None:
    client = billing_v1.CloudBillingClient()
    name = f"projects/{PROJECT_ID}"
    if not client.get_project_billing_info(name=name).billing_enabled:
        logging.info("Billing already disabled on %s", PROJECT_ID)
        return
    if DRY_RUN:
        logging.warning("DRY RUN: would disable billing on %s", PROJECT_ID)
        return
    logging.warning("Disabling billing on %s", PROJECT_ID)
    client.update_project_billing_info(
        name=name,
        project_billing_info=billing_v1.ProjectBillingInfo(billing_account_name=""),
    )


def percent_of_budget(payload: dict) -> float:
    budget = float(payload["budgetAmount"])
    return float(payload["costAmount"]) / budget * 100 if budget else 0.0


@functions_framework.cloud_event
def handle_budget_alert(cloud_event) -> None:
    payload = json.loads(base64.b64decode(cloud_event.data["message"]["data"]))
    percent = percent_of_budget(payload)
    logging.info("Budget %s at %.1f%%", payload.get("budgetDisplayName"), percent)

    if DELETE_AT is not None and percent >= float(DELETE_AT):
        delete_cloud_run_services()
    if DISABLE_AT is not None and percent >= float(DISABLE_AT):
        disable_billing()
