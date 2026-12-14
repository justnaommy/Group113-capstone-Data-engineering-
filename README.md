# Online Retail Data Platform (Capstone Project)

**Group 113 — Data Engineering Course (Cohort 1)**

An end-to-end **Extract → Load → Transform (ELT)** data engineering platform that extracts messy transactional data from a read-only Supabase PostgreSQL database (`shop` schema), loads it incrementally into a shared **Neon PostgreSQL** data warehouse (`staging` schema), and transforms it with **dbt** into a tested star schema (`analytics` schema) for business reporting.

---

## Group Members (Group 113 — Cohort 1)

| # | Member Name | Email |
| :--- | :--- | :--- |
| 1 | Ajiboye Joshua Omotayo | johnomo462@gmail.com |
| 2 | Akinsiku Temiloluwa Naomi | temiloluwaakinsiku2006@gmail.com |
| 3 | Augustine Oche | augustineoche02@gmail.com |
| 4 | Ayanlade Omowunmi | mercyomowunmi7@gmail.com |
| 5 | Benito Daniel | danbeengon@gmail.com |
| 6 | Cecilia Emmanuel | ceciliaemmanuel871@gmail.com |
| 7 | Chukwudi Ezekiel Ogadinma | adept2luv@gmail.com |
| 8 | Dickson Ezeoke Johnson | dicksonjohnson35@gmail.com |
| 9 | Emmanuel Igbeng | emmanueligbeng01@gmail.com |
| 10 | Olamilekan Ifeoluwa Ayomide | ayomidenelsoon@gmail.com |
| 11 | Olanubi Moses | olanubimoses25@gmail.com |
| 12 | Olulaja Olanrewaju | olulajaola@gmail.com |
| 13 | Oluwabukola Amoo | harbike88@gmail.com |
| 14 | Onah Emmanuel Ebube | onahebube5@gmail.com |
| 15 | Oyewunmi Ahmad Olamilekan | olamilekanahmad35@gmail.com |
| 16 | Patrick Joseph | josephkelechi305@gmail.com |
| 17 | Prosper Igbinoba | igbinobap4@gmail.com |
| 18 | Racheal Onoja | rachealonoja00@gmail.com |
| 19 | Robel Biruk | natim7520@gmail.com |
| 20 | Segun Ayobamidele | ayobamidelesegundaniel@gmail.com |

---

## 1. Problem Being Solved

The company's live e-commerce store runs on a normalized OLTP PostgreSQL database (`shop` schema). Analysts cannot report directly on it because:
- Heavy analytical queries can contend with live customer transactions.
- The source data contains real-world quality issues (duplicate customer emails, inconsistent order status casing, invalid product costs and item quantities, missing postal codes, and missing payment timestamps).
- Normalized OLTP tables require complex multi-table joins for routine business reporting.

This platform solves those problems by isolating analytics in a separate **Neon PostgreSQL** data warehouse, automating idempotent incremental ingestion in Python, and building a clean, tested star schema in dbt.

---

## 2. Architecture

```text
Source DB (Supabase PostgreSQL, schema: shop)     <- read-only
        |
        |  Extract + Load: Python (full + incremental via updated_at)
        v
Warehouse (Neon PostgreSQL): staging schema (raw copies + watermarks + run logs)
        |
        |  dbt (staging views -> analytics star schema)
        v
Warehouse (Neon PostgreSQL): analytics schema (facts and dimensions)
        |
        v
SQL Business Analysis (sql/analysis_queries.sql)
```

---

## 3. Technologies Used

- **Source Database:** Supabase PostgreSQL (`shop` schema, read-only via session pooler)
- **Data Warehouse:** Neon PostgreSQL (`staging` and `analytics` schemas, SSL enabled)
- **Extract & Load:** Python 3, `pandas`, `SQLAlchemy`, `psycopg2-binary`, `python-dotenv`
- **Transformations & Testing:** `dbt-postgres`
- **Analysis & Reporting:** PostgreSQL SQL (CTEs, `LAG`, `DENSE_RANK`, `NTILE`, `FILTER`)
- **Collaboration:** Git & GitHub (feature-branch workflow + Pull Requests)

---

## 4. Database & Pipeline Explanation

### Extract & Load (`feature/extraction-loading`)
- **Full Load:** Small/reference tables (`categories`, `products`, `customers`, `addresses`).
- **Incremental Load:** Large/changing tables (`orders`, `order_items`, `payments`) filtered by `updated_at > last_updated_at` using `staging.pipeline_watermarks`.
- **Chunking:** `order_items`, `orders`, and `payments` are extracted in 1,000-row chunks.
- **Idempotency:** Uses PostgreSQL `INSERT ... ON CONFLICT (<pk>) DO UPDATE` so re-runs never create duplicate rows.
- **Reliability:** 3-attempt retry logic on transient `OperationalError`s, with audit logs written to `logs/pipeline.log` and `staging.pipeline_run_log`.

### Transformations (`feature/dbt-transformations`)
- **Staging Views (`stg_*`):** Standardizes order/payment statuses, deduplicates customers by `customer_id` and flags duplicate emails, nullifies invalid product costs, filters invalid item quantities (`quantity > 0`), and maps states using `seeds/state_mapping.csv`.
- **Incremental Mart:** `fact_order_items` is materialized incrementally by `updated_at` (`unique_key='order_item_id'`).
- **Data Quality Report:** Full profiling findings and transformation handling are documented in [`docs/data_quality.md`](docs/data_quality.md).

---

## 5. Warehouse Design (Star Schema)

The `analytics` layer follows a star schema designed around two fact tables and three conformed dimensions:

| Table | Type | Grain / Role |
| :--- | :--- | :--- |
| `analytics.fact_order_items` | Fact (Incremental) | **1 row per `order_item_id`** (line item joined with order header status & date). |
| `analytics.fact_payments` | Fact | **1 row per `payment_id`** (payment attempt method, status, amount, date). |
| `analytics.dim_customer` | Dimension | **1 row per deduplicated customer** with address attributes. |
| `analytics.dim_product` | Dimension | **1 row per product** enriched with `category_name`. |
| `analytics.dim_date` | Dimension | **1 row per calendar day** (`2020-01-01` to `2030-12-31`, `date_key` `YYYYMMDD`). |

### Warehouse ERD

![Star Schema Warehouse ERD](docs/warehouse_erd.png)

*(Schema source: [`docs/warehouse_erd.dbml`](docs/warehouse_erd.dbml))*

### dbt Lineage Graph

![dbt Lineage Graph](docs/dbt_lineage.png)

---

## 6. How to Run the Project

### A. Clone & Set Up Environment
```bash
git clone git@github.com:justnaommy/Group113-capstone-Data-engineering-.git
cd Group113-capstone-Data-engineering-
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```
Fill in `.env` with your read-only `SOURCE_DB_*` (Supabase session pooler) and `WAREHOUSE_DB_URL` / `WAREHOUSE_DB_*` (Neon PostgreSQL with `sslmode=require`). Never commit `.env` or `profiles.yml`.

### B. Run Extract & Load (Python)
```bash
python -m src.db      # Verify Supabase source and Neon warehouse connections
python -m src.main    # Extract from shop.* and upsert into staging.*
```

### C. Run dbt Transformations & Tests (from `dbt_retail/`)
```bash
cd dbt_retail
set -a && source ../.env && set +a
dbt debug
dbt seed
dbt run
dbt test
dbt docs generate
```

### D. Run Business Analysis Queries
Execute [`sql/analysis_queries.sql`](sql/analysis_queries.sql) against the `analytics` schema in Neon (e.g., via `psql` or pgAdmin).

---

## 7. Five Business Questions (`sql/analysis_queries.sql`)

1. **Monthly Revenue & MoM Comparison:** Uses CTEs + `LAG()` over `fact_order_items` (`order_status = 'completed'`) joined to `dim_date`.
2. **Top 5 Products by Revenue per Category:** Uses `DENSE_RANK() OVER (PARTITION BY category_name ORDER BY SUM(line_total) DESC)`.
3. **Customer Lifetime Value & Tiers (Gold / Silver / Bronze):** Aggregates completed spend per customer and assigns tiers with `NTILE(3)`.
4. **Payment Success Rate by Method:** Queries `fact_payments` directly (avoiding order-item join fanout) to compute success rate `%` per `payment_method`.
5. **New vs. Returning Customers per Month:** Compares each customer's `activity_month` against their `MIN(order_month)` (`first_order_month`).

---

## 8. Team Contributions & Git Branch Strategy

| Branch | Owner | Scope |
| :--- | :--- | :--- |
| `main` | Coordinator | Stable, integrated codebase updated via Pull Requests only. |
| `feature/extraction-loading` | Person 1 (Naomi) | Staging/analytics DDL, Python EL pipeline (`src/*`), watermarks, chunking, retries, logging, and Neon integration. |
| `feature/dbt-transformations` | Person 2(Robel) | Star schema ERD (`docs/warehouse_erd.*`), dbt project (`dbt_retail/`), `stg_*` models, `state_mapping.csv` seed, marts, and dbt tests. |
| `feature/sql-analysis` | Person 3(Naomi) | Business analysis queries (`sql/analysis_queries.sql`), Data Quality Report (`docs/data_quality.md`), README, and QA validation. |
