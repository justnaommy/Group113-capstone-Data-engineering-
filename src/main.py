from datetime import datetime, timezone
import pandas as pd

from src.db import get_source_engine, get_warehouse_engine
from src.extract import extract_full, extract_incremental_chunks
from src.load import (
    get_watermark,
    init_warehouse_schema,
    log_pipeline_run,
    update_watermark,
    upsert_dataframe,
)
from src.logger import get_logger

logger = get_logger("main")

FULL_LOAD_TABLES = [
    ("categories", "category_id"),
    ("products", "product_id"),
    ("customers", "customer_id"),
    ("addresses", "address_id"),
]

INCREMENTAL_TABLES = [
    ("orders", "order_id", 1000),
    ("order_items", "order_item_id", 1000),
    ("payments", "payment_id", 1000),
]


def run_pipeline() -> None:
    """Run full and incremental extract-and-load from shop.* to staging.*."""
    logger.info("=== Starting Online Retail EL Pipeline ===")
    source_engine = get_source_engine()
    wh_engine = get_warehouse_engine()

    try:
        init_warehouse_schema(wh_engine)

        # 1. Full-load small / reference tables (idempotent upsert)
        for table_name, pk_col in FULL_LOAD_TABLES:
            started_at = datetime.now(timezone.utc)
            try:
                logger.info("[FULL] Extracting shop.%s...", table_name)
                df = extract_full(source_engine, table_name)
                rows_read = len(df)
                rows_loaded = upsert_dataframe(wh_engine, table_name, pk_col, df)
                log_pipeline_run(
                    wh_engine, started_at, table_name, "full", rows_read, rows_loaded, "SUCCESS"
                )
                logger.info(
                    "[FULL] %s complete: %d read, %d upserted.",
                    table_name,
                    rows_read,
                    rows_loaded,
                )
            except Exception as exc:
                logger.exception("[FULL] Failed on %s: %s", table_name, exc)
                log_pipeline_run(
                    wh_engine, started_at, table_name, "full", 0, 0, "FAILED", str(exc)
                )
                raise

        # 2. Incremental-load large / fast-changing tables via updated_at watermark
        for table_name, pk_col, chunk_size in INCREMENTAL_TABLES:
            started_at = datetime.now(timezone.utc)
            rows_read = 0
            rows_loaded = 0
            max_updated_at = None

            try:
                watermark = get_watermark(wh_engine, table_name)
                logger.info(
                    "[INCREMENTAL] Extracting shop.%s (watermark=%s, chunk_size=%d)...",
                    table_name,
                    watermark,
                    chunk_size,
                )

                for chunk in extract_incremental_chunks(
                    source_engine, table_name, watermark=watermark, chunk_size=chunk_size
                ):
                    rows_read += len(chunk)
                    loaded = upsert_dataframe(wh_engine, table_name, pk_col, chunk)
                    rows_loaded += loaded

                    chunk_max = pd.to_datetime(chunk["updated_at"]).max()
                    if max_updated_at is None or chunk_max > max_updated_at:
                        max_updated_at = chunk_max

                if max_updated_at is not None:
                    update_watermark(wh_engine, table_name, max_updated_at.to_pydatetime(), rows_loaded)

                log_pipeline_run(
                    wh_engine, started_at, table_name, "incremental", rows_read, rows_loaded, "SUCCESS"
                )
                logger.info(
                    "[INCREMENTAL] %s complete: %d read, %d upserted (new watermark=%s).",
                    table_name,
                    rows_read,
                    rows_loaded,
                    max_updated_at or watermark,
                )
            except Exception as exc:
                logger.exception("[INCREMENTAL] Failed on %s: %s", table_name, exc)
                log_pipeline_run(
                    wh_engine,
                    started_at,
                    table_name,
                    "incremental",
                    rows_read,
                    rows_loaded,
                    "FAILED",
                    str(exc),
                )
                raise

        logger.info("=== EL Pipeline Finished Successfully ===")
    finally:
        source_engine.dispose()
        wh_engine.dispose()


if __name__ == "__main__":
    run_pipeline()
