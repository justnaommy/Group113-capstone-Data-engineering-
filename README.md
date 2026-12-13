# Online Retail Data Platform (Capstone Project)

An end-to-end **Extract → Load → Transform (ELT)** data engineering pipeline that extracts transactional retail data from a read-only Supabase PostgreSQL source (`shop` schema), loads it incrementally into a shared Neon PostgreSQL data warehouse (`staging` schema), and transforms it with **dbt** into a tested star schema (`analytics` schema) for business reporting.

---

## Architecture

```text
Source DB (Supabase PostgreSQL, schema: shop)     <- read-only
        |
        |  Extract + Load: Python (full + incremental via updated_at)
        v
Warehouse (Neon PostgreSQL): staging schema (raw copies + watermarks + run logs)
        |
        |  dbt (staging -> marts)
        v
Warehouse (Neon PostgreSQL): analytics schema (star schema: facts and dimensions)
        |
        v
SQL analysis (5 business questions)
```

---

## Git Branch Strategy & Team Collaboration

All team members work on dedicated feature branches and merge into `main` via Pull Requests (never commit directly to `main`, and never commit `.env`, `profiles.yml`, or `logs/`).

| Branch | Owner | Purpose & Scope |
| :--- | :--- | :--- |
| `main` | Coordinator | Stable, integrated production codebase. Updated only via reviewed Pull Requests. |
| `feature/extraction-loading` | Person 1 | Staging/analytics DDL (`sql/warehouse_ddl.sql`) and Python EL pipeline (`src/config.py`, `src/db.py`, `src/logger.py`, `src/extract.py`, `src/load.py`, `src/main.py`) with watermarks, chunking, retries, and idempotency. |
| `feature/dbt-transformations` | Person 2 | Warehouse star schema ERD (`docs/warehouse_erd.md`), dbt configuration, `stg_*` cleaning models, seed data, `dim_*` & `fact_*` marts, dbt tests, and lineage docs. |
| `feature/sql-analysis` | Person 3 | Business analysis queries (`sql/analysis_queries.sql`), Data Quality Report (`docs/data_quality.md`), README polish, and end-to-end QA verification. |

---

## Setup & How to Run

### 1. Clone & Install Dependencies
```bash
git clone git@github.com:justnaommy/Group113-capstone-Data-engineering-.git
cd Group113-capstone-Data-engineering-
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 2. Configure Environment Variables
```bash
cp .env.example .env
```
Fill in `.env` with:
* `SOURCE_DB_*`: Supabase **session pooler** read-only credentials (`learner_ro.<project-ref>`).
* `WAREHOUSE_DB_URL` and `WAREHOUSE_DB_*`: Shared Neon PostgreSQL direct connection details (`sslmode=require`).

### 3. Test Connections & Run Extract-and-Load (Python)
```bash
# Verify source (Supabase) and warehouse (Neon) connectivity
python -m src.db

# Run full + incremental EL pipeline (writes logs to logs/pipeline.log)
python -m src.main
```
**Why Python for Extract & Load?** Using Python (`pandas` + `SQLAlchemy` + `psycopg2-binary`) gives full control over `updated_at` watermarks, memory-safe chunked reads on `order_items`, `INSERT ... ON CONFLICT DO UPDATE` idempotency, 3-attempt connection retries, and audit logging to both `logs/pipeline.log` and `staging.pipeline_run_log`.

### 4. Run dbt Transformations
```bash
cd dbt_project
set -a && source ../.env && set +a
dbt debug --profiles-dir .
dbt seed --profiles-dir .
dbt run --profiles-dir .
dbt test --profiles-dir .
dbt docs generate --profiles-dir .
```

---

## Learning Progress Tracker

### Concepts Introduced
- OLTP (normalized transactional source) vs. OLAP (denormalized analytical warehouse)
- Why a separate warehouse protects live store transactions
- Secret management with `.env`, `.env.example`, and `.gitignore`
- Supabase session pooler and closing DB connections with context managers
- Python Extract & Load vs. managed ingestion (Airbyte)
- Full load vs. incremental loading (`updated_at` watermark) and chunked reads
- Idempotency with `INSERT ... ON CONFLICT DO UPDATE`
- Transient error retries (3 attempts) and pipeline audit logging
- Cloud warehouse SSL configuration (Neon direct vs. pooled URLs)

### Questions Answered & Technical Decisions
- Explained the project goal, warehouse isolation, and OLTP vs. OLAP differences.
- Selected **Option 1: Python** for Extract & Load to control chunking, watermarks, retries, and logging.
- Explained why checking for `NULL`s, duplicates, and invalid numbers prevents double-counting revenue.
- Configured shared **Neon PostgreSQL** warehouse alongside read-only Supabase source.

### Tasks Completed & Verified
- [x] Project folder structure, `.gitignore`, `.env.example`, `requirements.txt`
- [x] Source & warehouse DB connection helpers (`src/config.py`, `src/db.py`)
- [x] Source data profiling across all 7 `shop.*` tables (found duplicate emails, inconsistent order `status` casing, missing `postal_code`, invalid `cost_price` and `quantity`)
- [x] Staging DDL (`sql/warehouse_ddl.sql`) and Python EL pipeline (`src/logger.py`, `src/extract.py`, `src/load.py`, `src/main.py`)
- [x] Verified idempotent re-run (0 duplicates) and 3-attempt failure retry behavior
- [x] Verified shared Neon warehouse connectivity (`neondb`), `dbt debug`, and full Supabase → Neon load

### Areas Needing More Practice / Upcoming
- [ ] Star schema modeling (`docs/warehouse_erd.md`: fact grain, dimensions, surrogate keys)
- [ ] dbt staging/mart models, seed, tests, and lineage graph (`dbt_project/`)
- [ ] Analytical SQL queries (`sql/analysis_queries.sql`: CTEs, `LAG`, window ranking, retention)
- [ ] Data Quality Report (`docs/data_quality.md`) and final team PR merges into `main`
