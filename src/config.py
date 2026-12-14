import os
from dataclasses import dataclass
from dotenv import load_dotenv
from sqlalchemy.engine import URL, make_url

load_dotenv()


@dataclass(frozen=True)
class DbConfig:
    host: str
    port: int
    database: str
    user: str
    password: str

    def to_sqlalchemy_url(self) -> URL:
        return URL.create(
            drivername="postgresql+psycopg2",
            username=self.user,
            password=self.password,
            host=self.host,
            port=self.port,
            database=self.database,
        )


def _require_env(key: str) -> str:
    value = os.getenv(key)
    if not value:
        raise ValueError(f"Missing required environment variable: {key}")
    return value


def get_source_config() -> DbConfig:
    """Return read-only Supabase source configuration (unchanged)."""
    return DbConfig(
        host=_require_env("SOURCE_DB_HOST"),
        port=int(_require_env("SOURCE_DB_PORT")),
        database=_require_env("SOURCE_DB_NAME"),
        user=_require_env("SOURCE_DB_USER"),
        password=_require_env("SOURCE_DB_PASSWORD"),
    )


def get_warehouse_url() -> URL:
    """
    Return SQLAlchemy URL for the warehouse (Neon or local Postgres).
    Prefers WAREHOUSE_DB_URL if set (preserving sslmode/channel_binding).
    """
    raw_url = os.getenv("WAREHOUSE_DB_URL")
    if raw_url:
        if raw_url.startswith("postgres://"):
            raw_url = raw_url.replace("postgres://", "postgresql+psycopg2://", 1)
        elif raw_url.startswith("postgresql://"):
            raw_url = raw_url.replace("postgresql://", "postgresql+psycopg2://", 1)
        return make_url(raw_url)

    return DbConfig(
        host=_require_env("WAREHOUSE_DB_HOST"),
        port=int(_require_env("WAREHOUSE_DB_PORT")),
        database=_require_env("WAREHOUSE_DB_NAME"),
        user=_require_env("WAREHOUSE_DB_USER"),
        password=_require_env("WAREHOUSE_DB_PASSWORD"),
    ).to_sqlalchemy_url()
