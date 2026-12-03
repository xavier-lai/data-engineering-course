from typing import Optional

from fastapi import APIRouter, Query
from google.cloud import bigquery

from .pagination import fetch_page
from .security import check_token

router = APIRouter()


@router.get("/events", tags=["Events"])
async def get_all_events(
    token: str,
    city: Optional[str] = Query(
        default=None, description="Filter events by city (case-insensitive)"
    ),
    page: int = Query(default=1, ge=1, description="Page number"),
):
    """
    Fetch events from the BigQuery table, optionally filtered by city.
    """
    check_token(token)

    where, params = "", []
    if city:
        where = "WHERE LOWER(city) = LOWER(@city)"
        params.append(bigquery.ScalarQueryParameter("city", "STRING", city))

    return fetch_page(where, params, page)
