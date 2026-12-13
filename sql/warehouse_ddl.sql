-- ============================================================
-- Online Retail Data Warehouse - Staging & Analytics DDL
-- ============================================================

CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS analytics;

-- ------------------------------------------------------------
-- Pipeline Metadata Tables (Watermarks & Run History)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS staging.pipeline_watermarks (
    table_name       TEXT PRIMARY KEY,
    last_updated_at  TIMESTAMPTZ NOT NULL,
    last_run_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    rows_loaded      INT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS staging.pipeline_run_log (
    run_id           SERIAL PRIMARY KEY,
    run_started_at   TIMESTAMPTZ NOT NULL,
    run_finished_at  TIMESTAMPTZ,
    table_name       TEXT NOT NULL,
    load_type        TEXT NOT NULL,
    rows_read        INT NOT NULL DEFAULT 0,
    rows_loaded      INT NOT NULL DEFAULT 0,
    status           TEXT NOT NULL,
    error_message    TEXT
);

-- ------------------------------------------------------------
-- Staging Tables (Raw Copies of shop.* Source Tables)
-- Note: Nullable columns are preserved so dirty source rows
-- can land in staging and be cleaned/tested downstream in dbt.
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS staging.categories (
    category_id    INT PRIMARY KEY,
    category_name  TEXT,
    description    TEXT,
    created_at     TIMESTAMPTZ,
    updated_at     TIMESTAMPTZ,
    _loaded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS staging.customers (
    customer_id    BIGINT PRIMARY KEY,
    first_name     TEXT,
    last_name      TEXT,
    email          TEXT,
    phone          TEXT,
    signup_date    DATE,
    is_active      BOOLEAN,
    created_at     TIMESTAMPTZ,
    updated_at     TIMESTAMPTZ,
    _loaded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS staging.addresses (
    address_id     BIGINT PRIMARY KEY,
    customer_id    BIGINT,
    address_type   TEXT,
    address_line   TEXT,
    city           TEXT,
    state          TEXT,
    country        TEXT,
    postal_code    TEXT,
    is_default     BOOLEAN,
    created_at     TIMESTAMPTZ,
    updated_at     TIMESTAMPTZ,
    _loaded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS staging.products (
    product_id     BIGINT PRIMARY KEY,
    category_id    INT,
    sku            TEXT,
    product_name   TEXT,
    unit_price     NUMERIC,
    cost_price     NUMERIC,
    is_active      BOOLEAN,
    created_at     TIMESTAMPTZ,
    updated_at     TIMESTAMPTZ,
    _loaded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS staging.orders (
    order_id             BIGINT PRIMARY KEY,
    customer_id          BIGINT,
    shipping_address_id  BIGINT,
    order_date           TIMESTAMPTZ,
    status               TEXT,
    total_amount         NUMERIC,
    created_at           TIMESTAMPTZ,
    updated_at           TIMESTAMPTZ,
    _loaded_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS staging.order_items (
    order_item_id  BIGINT PRIMARY KEY,
    order_id       BIGINT,
    product_id     BIGINT,
    quantity       INT,
    unit_price     NUMERIC,
    discount_pct   NUMERIC,
    created_at     TIMESTAMPTZ,
    updated_at     TIMESTAMPTZ,
    _loaded_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS staging.payments (
    payment_id       BIGINT PRIMARY KEY,
    order_id         BIGINT,
    payment_method   TEXT,
    payment_status   TEXT,
    amount           NUMERIC,
    transaction_ref  TEXT,
    paid_at          TIMESTAMPTZ,
    created_at       TIMESTAMPTZ,
    updated_at       TIMESTAMPTZ,
    _loaded_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
