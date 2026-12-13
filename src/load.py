from datetime import datetime, timezone
from pathlib import Path
from typing import Optional
import pandas as pd
from sqlalchemy import MetaData, Table, text
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.engine import Engine

from src.db import db_connection
from src.logger import get_logger

DDL_PATH = Path(__file__).resolve().parent.parent / "sql" / "warehouse_ddl.sql"
logger = get_logger("load")


def init_warehouse_schema(wh_engine: Engine) -> None:
    """Create staging/analytics schemas and tables if they do not exist."""
    ddl_sql = DDL_PATH.read_text(encoding="utf-8")
    with db_connection(wh_engine) as conn:
        conn.execute(text(ddl_sql))
        conn.commit()
    logger.info("Verified warehouse schemas and staging tables via %s", DDL_PATH.name)


def get_watermark(wh_engine: Engine, table_name: str) -> Optional[datetime]:
    """Return the last successful updated_at watermark for a table, or None."""
    query = text(
        "SELECT last_updated_at FROM staging.pipeline_watermarks WHERE table_name = :t;"
    )
    with db_connection(wh_engine) as conn:
        return conn.execute(query, {"t": table_name}).scalar()


def update_watermark(
    wh_engine: Engine,
    table_name: str,
    last_updated_at: datetime,
    rows_loaded: int,
) -> None:
    """Record the latest updated_at watermark after a successful load."""
    query = text(
        """
        INSERT INTO staging.pipeline_watermarks (table_name, last_updated_at, last_run_at, rows_loaded)
        VALUES (:t, :wm, NOW(), :rows)
        ON CONFLICT (table_name) DO UPDATE SET
            last_updated_at = EXCLUDED.last_updated_at,
            last_run_at = NOW(),
            rows_loaded = EXCLUDED.rows_loaded;
        """
    )
    with db_connection(wh_engine) as conn:
        conn.execute(query, {"t": table_name, "wm": last_updated_at, "rows": rows_loaded})
        conn.commit()


def log_pipeline_run(
    wh_engine: Engine,
    run_started_at: datetime,
    table_name: str,
    load_type: str,
    rows_read: int,
    rows_loaded: int,
    status: str,
    error_message: Optional[str] = None,
) -> None:
    """Insert a run audit record into staging.pipeline_run_log."""
    query = text(
        """
        INSERT INTO staging.pipeline_run_log (
            run_started_at, run_finished_at, table_name, load_type,
            rows_read, rows_loaded, status, error_message
        )
        VALUES (:started, NOW(), :t, :ltype, :r_read, :r_loaded, :status, :err);
        """
    )
    with db_connection(wh_engine) as conn:
        conn.execute(
            query,
            {
                "started": run_started_at,
                "t": table_name,
                "ltype": load_type,
                "r_read": rows_read,
                "r_loaded": rows_loaded,
                "status": status,
                "err": error_message,
            },
        )
        conn.commit()


def _clean_records(df: pd.DataFrame) -> list[dict]:
    """Convert DataFrame rows to dicts, turning NaN/NaT into Python None."""
    records = df.to_dict(orient="records")
    cleaned = []
    for row in records:
        cleaned.append(
            {k: (None if pd.isna(v) else v) for k, v in row.items()}
        )
    return cleaned


def upsert_dataframe(
    wh_engine: Engine,
    table_name: str,
    pk_column: str,
    df: pd.DataFrame,
) -> int:
    """Idempotently upsert a DataFrame into staging.<table_name>."""
    if df.empty:
        return 0

    metadata = MetaData(schema="staging")
    table = Table(table_name, metadata, autoload_with=wh_engine)

    records = _clean_records(df)
    update_cols = [col for col in df.columns if col != pk_column]

    stmt = pg_insert(table).values(records)
    update_mapping = {col: getattr(stmt.excluded, col) for col in update_cols}
    update_mapping["_loaded_at"] = text("NOW()")

    upsert_stmt = stmt.on_conflict_do_update(
        index_elements=[pk_column],
        set_=update_mapping,
    )

    with db_connection(wh_engine) as conn:
        conn.execute(upsert_stmt)
        conn.commit()

    return len(records)
