# 5–10 Minute Demo Guide: Online Retail Data Platform

## 1. Architecture Overview (1 min)
- **Show:** `README.md` architecture diagram & `docs/warehouse_erd.png` (once merged from `feature/dbt-transformations`).
- **Key explanation:**
  - Our live e-commerce store runs on a read-only **Supabase PostgreSQL** (`shop` schema, OLTP).
  - We isolate analytics in a shared **Neon PostgreSQL** data warehouse (`staging` + `analytics` schemas, OLAP) so reporting queries never impact live transactions.

---

## 2. Extract & Load: Supabase → Neon Staging (2 min)
- **Show:** `src/config.py`, `src/db.py`, `src/extract.py`, `src/load.py`, `src/main.py`, `sql/warehouse_ddl.sql`.
- **Commands to run:**
  ```bash
  python -m src.db
  python -m src.main
  ```
- **Expected output:**
  - `src.db` confirms Supabase (`shop.customers: 310`) and Neon (`neondb`).
  - `src.main` full-loads `categories` (8), `products` (48), `customers` (310), `addresses` (465) and incrementally loads `orders` (1,500), `order_items` (3,651 in 1,000-row chunks), and `payments` (1,583).
  - Running `python -m src.main` a second time reads `0` new rows for incremental tables and keeps exact counts (**idempotent via `INSERT ... ON CONFLICT DO UPDATE`**).
- **Failure & recovery evidence:**
  - Show `logs/pipeline.log` and `staging.pipeline_run_log` where a simulated wrong password triggered 3 retries (`3s` apart), logged `FAILED`, and left watermarks and staging data intact.

---

## 3. Data Quality & dbt Transformations (2–3 min)
- **Show:** `docs/data_quality.md`, `dbt_retail/models/staging/`, `dbt_retail/models/marts/`, `docs/dbt_lineage.png`.
- **Commands to run (from `dbt_retail/`):**
  ```bash
  set -a && source ../.env && set +a
  dbt debug --profiles-dir .
  dbt seed --profiles-dir .
  dbt run --profiles-dir .
  dbt test --profiles-dir .
  ```
- **Expected output:**
  - `dbt seed`: `PASS=1` (`analytics.state_mapping`, 13 rows).
  - `dbt run`: `PASS=12` (7 `staging.stg_*` views + `dim_customer` 310, `dim_product` 48, `dim_date` 4,018, `fact_order_items` 3,646 incremental, `fact_payments` 1,583).
  - `dbt test`: `PASS=14` (`not_null`, `unique`, `relationships`, `accepted_values`).
- **Key explanation:**
  - Explain how `stg_orders` rescued 137 completed orders (`'Completed'`, `'COMPLETE'`), `stg_customers` deduplicated 10 duplicate email groups, and `stg_order_items` filtered 5 invalid `quantity <= 0` rows.

---

## 4. Business Analysis Queries (2 min)
- **Show:** `sql/analysis_queries.sql` and run against `neondb.analytics`.
- **Expected output:**
  1. **Monthly Revenue + MoM `LAG`:** 12 monthly rows (`2026-01` to `2026-12`).
  2. **Top 5 Products per Category:** 40 rows (8 categories × 5 products).
  3. **Customer LTV & Tiers:** 310 customers segmented into Gold / Silver / Bronze via `NTILE(3)`.
  4. **Payment Success Rate:** 5 payment methods queried directly from `fact_payments` (avoiding order-item join fanout).
  5. **New vs. Returning Customers:** 12 monthly rows comparing `activity_month` vs. `first_order_month`.
