from functools import wraps
from typing import Any, Callable, Dict

from fastapi import HTTPException
from google.cloud import bigquery
from pandas import DataFrame

from ..db._config import DB_TABLE
from ..db.fetch_events import execute_query_against_db

PAGE_SIZE = 10


def paginate(page_size: int = 10):
    """
    A decorator to handle pagination for endpoints.
    Adds metadata about total items, pages, and the current page.
    """

    def decorator(func: Callable):
        @wraps(func)
        async def wrapper(*args, **kwargs) -> Dict[str, Any]:
            # Extract the page number from the kwargs
            page = kwargs.pop("page", 1)
            result = await func(*args, **kwargs)

            if not isinstance(result, DataFrame):
                raise ValueError(
                    "The decorated function must return a pandas DataFrame."
                )

            # Pagination logic
            start_idx = (page - 1) * page_size
            end_idx = start_idx + page_size
            paginated_df = result.iloc[start_idx:end_idx]

            return {
                "data": paginated_df.to_dict(orient="records"),
                "metadata": {
                    "total_pages": (len(result) + page_size - 1) // page_size,
                    "page": page,
                    "page_size": page_size,
                    "total_items": len(result),
                },
            }

        return wrapper

    return decorator


def fetch_page(
    where: str,
    filter_params: list[bigquery.ScalarQueryParameter],
    page: int,
    page_size: int = PAGE_SIZE,
) -> dict[str, Any]:
    """
    Fetch one page of events, with filtering, sorting and pagination done in BigQuery:
    only `page_size` rows are downloaded, not the whole table.

    `where` must be a constant SQL fragment ("" or "WHERE ... @param ...").
    Every value coming from the user goes in `filter_params`, never in the SQL text:
    this is what prevents SQL injection.
    """
    params = filter_params + [
        bigquery.ScalarQueryParameter("limit", "INT64", page_size),
        bigquery.ScalarQueryParameter("offset", "INT64", (page - 1) * page_size),
    ]

    # COUNT(*) OVER () is the total number of rows matching the filter, before LIMIT.
    query = f"""
        SELECT *, COUNT(*) OVER () AS total_items
        FROM `{DB_TABLE}`
        {where}
        ORDER BY starts_at, event_id
        LIMIT @limit OFFSET @offset
    """

    try:
        events_df = execute_query_against_db(query, query_params=params)

        if events_df.empty:
            # Empty page: no row to read the total from (no match, or page past the end).
            count_query = f"SELECT COUNT(*) AS total_items FROM `{DB_TABLE}` {where}"
            count_df = execute_query_against_db(count_query, query_params=filter_params)
            total_items = int(count_df["total_items"].iloc[0])
        else:
            total_items = int(events_df["total_items"].iloc[0])
    except RuntimeError as e:
        raise HTTPException(status_code=500, detail=f"Error fetching events: {e}")

    data = events_df.drop(columns="total_items")
    # NaN / NaT are not valid JSON: send null instead.
    records = data.astype(object).where(data.notna(), None).to_dict(orient="records")

    return {
        "data": records,
        "metadata": {
            "total_pages": (total_items + page_size - 1) // page_size,
            "page": page,
            "page_size": page_size,
            "total_items": total_items,
        },
    }
