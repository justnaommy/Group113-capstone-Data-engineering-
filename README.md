# Online Retail Data Platform (Capstone Project)

An end-to-end **Extract → Load → Transform (ELT)** data engineering pipeline that extracts transactional retail data from a read-only Supabase PostgreSQL source (`shop` schema), loads it incrementally into a local PostgreSQL data warehouse (`staging` schema), and transforms it with **dbt** into a tested star schema (`analytics` schema) for business reporting.

---

## Architecture

```
Source DB (Supabase PostgreSQL, schema: shop)     <- read-only
        |
        |  Extract + Load: Python (full + incremental)
        v
Warehouse: staging schema (raw copies of source tables)
        |
        |  dbt (staging -> marts)
        v
Warehouse: analytics schema (star schema: facts and dimensions)
        |
        v
SQL analysis (5 business questions)
```

---

## Learning Progress Tracker

### Concepts Introduced
- OLTP (normalized transactional source) vs. OLAP (denormalized analytical warehouse)
- Why a separate warehouse protects live store transactions
- Secret management with `.env` and `.gitignore`
- Python Extract & Load vs. managed ingestion (Airbyte)

### Questions Answered & Technical Decisions
- Explained the project goal, warehouse isolation, and OLTP vs. OLAP differences.
- Selected **Option 1: Python** for Extract & Load to gain full control over chunking, watermarks, retries, and logging.

### Areas Understood Well
- Core purpose of ELT and separating transactional vs. analytical workloads
- Keeping credentials out of version control using `.env`

### Areas Needing More Practice / Upcoming
- [ ] Local PostgreSQL warehouse setup & source connection verification
- [ ] Source data exploration & data quality profiling
- [ ] Star schema modeling (fact grain, dimensions, surrogate keys)
- [ ] Idempotent incremental extraction (watermarks, chunking, retries, logging)
- [ ] dbt staging/mart models, seeds, and tests
- [ ] Analytical SQL queries (CTEs, `LAG`, window ranking, retention)
