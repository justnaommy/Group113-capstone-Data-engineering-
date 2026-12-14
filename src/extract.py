import time
from typing import Callable, Iterator, Optional, TypeVar
import pandas as pd
from sqlalchemy import text
from sqlalchemy.engine import Engine
from sqlalchemy.exc import OperationalError

from src.db import db_connection
from src.logger import get_logger

T = TypeVar("T")
logger = get_logger("extract")


def retry_operation(
    func: Callable[[], T],
    max_attempts: int = 3,
    delay_seconds: int = 3,
    operation_name: str = "database operation",
) -> T:
    """Retry a callable on transient database connection errors."""
    last_err: Optional[Exception] = None
    for attempt in range(1, max_attempts + 1):
        try:
            return func()
        except OperationalError as err:
            last_err = err
            logger.warning(
                "%s failed (attempt %d/%d): %s",
                operation_name,
                attempt,
                max_attempts,
                err,
            )
            if attempt < max_attempts:
                logger.info("Retrying in %d seconds...", delay_seconds)
                time.sleep(delay_seconds)
    raise OperationalError(
        f"{operation_name} failed after {max_attempts} attempts",
        params=None,
        orig=last_err,
    ) from last_err


def extract_full(engine: Engine, table_name: str) -> pd.DataFrame:
    """Extract an entire table from the read-only shop schema."""
    def _run() -> pd.DataFrame:
        query = text(f"SELECT * FROM shop.{table_name};")
        with db_connection(engine) as conn:
            return pd.read_sql_query(query, conn)

    return retry_operation(_run, operation_name=f"extract_full(shop.{table_name})")


def extract_incremental_chunks(
    engine: Engine,
    table_name: str,
    watermark: Optional[object] = None,
    chunk_size: int = 1000,
) -> Iterator[pd.DataFrame]:
    """
    Extract new or updated rows from shop.<table_name> in memory-safe chunks.
    Uses updated_at > watermark when a watermark exists.
    """
    def _fetch_chunk(offset: int) -> pd.DataFrame:
        if watermark is not None:
            query = text(
                f"SELECT * FROM shop.{table_name} "
                f"WHERE updated_at > :watermark "
                f"ORDER BY updated_at ASC "
                f"LIMIT :limit OFFSET :offset;"
            )
            params = {"watermark": watermark, "limit": chunk_size, "offset": offset}
        else:
            query = text(
                f"SELECT * FROM shop.{table_name} "
                f"ORDER BY updated_at ASC "
                f"LIMIT :limit OFFSET :offset;"
            )
            params = {"limit": chunk_size, "offset": offset}

        with db_connection(engine) as conn:
            return pd.read_sql_query(query, conn, params=params)

    offset = 0
    while True:
        chunk = retry_operation(
            lambda off=offset: _fetch_chunk(off),
            operation_name=f"extract_incremental(shop.{table_name}, offset={offset})",
        )
        if chunk.empty:
            break
        yield chunk
        if len(chunk) < chunk_size:
            break
        offset += chunk_size
