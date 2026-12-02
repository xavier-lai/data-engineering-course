from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings

# src/event_api/.env, wherever the app is started from. Missing in Docker/Cloud Run,
# where real environment variables are used instead.
ENV_FILE = Path(__file__).resolve().parents[1] / ".env"


class Settings(BaseSettings):
    accepted_token: str = Field(alias="accepted_token")
    gcp_project_id: str = Field(alias="gcp_project_id")
    bq_dataset_name: str = Field(alias="bq_dataset_name")
    bq_table_name: str = Field(alias="bq_table_name")
    # Path to a service account key. Only for local development: on Cloud Run it stays
    # empty and the service account attached to the service is used instead.
    service_account_fp: str | None = None

    class Config:
        env_file = ENV_FILE
        populate_by_name = True  # Allow using field names in code


settings = Settings()
