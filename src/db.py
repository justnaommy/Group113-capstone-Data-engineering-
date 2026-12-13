from contextlib import contextmanager
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine
from src.config import get_source_config, get_warehouse_config


def get_source_engine() -> Engine:
    """Create a SQLAlchemy engine for the read-only Supabase source."""
    url = get_source_config().to_sqlalchemy_url()
    return create_engine(url, pool_pre_ping=True)


def get_warehouse_engine() -> Engine:
    """Create a SQLAlchemy engine for the local PostgreSQL warehouse."""
    url = get_warehouse_config().to_sqlalchemy_url()
    return create_engine(url, pool_pre_ping=True)


@contextmanager
def db_connection(engine: Engine):
    """Context manager that ensures connections are always closed after use."""
    conn = engine.connect()
    try:
        yield conn
    finally:
        conn.close()


def test_connections() -> None:
    """Verify connectivity to both source (shop.customers) and local warehouse."""
    source_engine = get_source_engine()
    try:
        with db_connection(source_engine) as conn:
            count = conn.execute(text("SELECT COUNT(*) FROM shop.customers;")).scalar()
            print(f"[OK] Source DB connected! shop.customers row count: {count}")
    finally:
        source_engine.dispose()

    wh_engine = get_warehouse_engine()
    try:
        with db_connection(wh_engine) as conn:
            ok = conn.execute(text("SELECT 1;")).scalar()
            print(f"[OK] Warehouse DB connected! Health check returned: {ok}")
    finally:
        wh_engine.dispose()


if __name__ == "__main__":
    test_connections()
