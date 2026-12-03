from datetime import date
from typing import Optional

from fastapi import APIRouter, HTTPException, Query
from google.cloud import bigquery

from .pagination import fetch_page
from .security import check_token

router = APIRouter()


@router.get("/events/search", tags=["Events"])
async def search_events(
    token: str,
    artistName: Optional[str] = Query(
        default=None,
        description="Filter events by artist name (contains, case-insensitive)",
    ),
    venueName: Optional[str] = Query(
        default=None,
        description="Filter events by venue name (contains, case-insensitive)",
    ),
    date_range: Optional[str] = Query(
        default=None, description="Date range 'YYYY-MM-DD,YYYY-MM-DD'"
    ),
    city: Optional[str] = Query(
        default=None, description="Filter events by city (contains, case-insensitive)"
    ),
    page: int = Query(default=1, ge=1, description="Page number"),
):
    """
    Search for events by artist name, venue name, date range, and city.

    The filters are applied in BigQuery. Values are sent as query parameters, never
    written into the SQL text, so they cannot change the query (no SQL injection).
    """
    check_token(token)

    # The SQL fragments below are constants; only the @parameters carry user input.
    # STRPOS (not LIKE) so that "%" and "_" typed by the user are plain characters.
    conditions, params = [], []
    for value, name, column in (
        (artistName, "artist_name", "artist_name"),
        (venueName, "venue_name", "venue_name"),
        (city, "city", "city"),
    ):
        if value:
            conditions.append(f"STRPOS(LOWER({column}), LOWER(@{name})) > 0")
            params.append(bigquery.ScalarQueryParameter(name, "STRING", value))

    if date_range:
        try:
            start_date, end_date = (
                date.fromisoformat(part.strip()) for part in date_range.split(",")
            )
        except ValueError:
            raise HTTPException(
                status_code=400,
                detail="Invalid date_range format. Use 'YYYY-MM-DD,YYYY-MM-DD'.",
            )
        conditions.append("DATE(starts_at) BETWEEN @start_date AND @end_date")
        params.append(bigquery.ScalarQueryParameter("start_date", "DATE", start_date))
        params.append(bigquery.ScalarQueryParameter("end_date", "DATE", end_date))

    where = "WHERE " + " AND ".join(conditions) if conditions else ""
    return fetch_page(where, params, page)
