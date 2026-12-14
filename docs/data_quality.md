# Data Quality Report (`shop` Source → `staging` → `analytics`)

## 1. Executive Summary

During source profiling of the read-only Supabase PostgreSQL database (`shop` schema) and staging tables (`neondb.staging`), we identified multiple data-quality issues across 6 of the 7 source tables. Without cleaning, these defects would cause double-counted revenue, lost completed orders, broken joins, and inaccurate profit margins.

This report distinguishes clearly between:
- **Discovered Issues:** Verified directly against the live `shop` tables (310 customers, 465 addresses, 48 products, 8 categories, 1,500 orders, 3,651 order items, 1,583 payments).
- **Planned / Implemented Handling:** How Person 2's dbt staging models (`dbt_retail/models/staging/stg_*.sql`) address these issues, plus **schema alignment items** caught during QA that still need to be resolved before `dbt run` succeeds on `neondb`.

---

## 2. Discovered Source Data Quality Issues

| Table | Issue Discovered | Observed Count | Business Impact if Ignored |
| :--- | :--- | :--- | :--- |
| `customers` | Missing `email` (`NULL` or empty) | **15** of 310 rows | Broken customer contact lookups; `NOT NULL` test failures. |
| `customers` | Missing `phone` (`NULL` or empty) | **12** of 310 rows | Incomplete customer contact records. |
| `customers` | Duplicate customer `email` groups (case-insensitive) | **10** groups (20 rows for 10 emails) | Double-counting customer counts and splitting LTV across duplicate IDs. |
| `customers` | Unnormalized `email` & `first_name` casing/whitespace | **18** emails, **10** first names | Failed email matching and messy reporting labels. |
| `products` | Invalid `cost_price` (`<= 0` or `NULL`) | **5** of 48 rows | Corrupt gross margin / profit calculations. |
| `addresses` | Missing `postal_code` (`NULL` or empty) | **465** of 465 rows (100%) | Postal-level geographic reporting is unavailable. |
| `addresses` | Unnormalized `state` casing | **57** of 465 rows | Fragmented regional aggregations (e.g., `lagos` vs `Lagos`). |
| `orders` | Inconsistent `status` casing/labels (`'completed'` 822, `'Completed'` 69, `'COMPLETE'` 68) | **137** of 959 completed orders | Filtering `status = 'completed'` would silently drop **137 valid orders** (~14% of completed orders). |
| `orders` | Invalid `total_amount` (`<= 0` or `NULL`) | **16** of 1,500 rows | Distorted order-header revenue totals. |
| `order_items` | Invalid `quantity` (`<= 0` or `NULL`) | **5** of 3,651 rows | Negative or zero line-item quantities distorting unit sales and revenue. |
| `payments` | Missing `paid_at` timestamp | **302** of 1,583 rows | `NULL` payment dates on failed/pending attempts breaking `dim_date` joins. |
| `payments` | Missing `transaction_ref` | **85** of 1,583 rows (matches 85 `pending` payments) | Missing gateway audit trail for pending payments. |

*(Note: `categories` had 8 clean rows with no missing or duplicate category names.)*

---

## 3. How Issues Are Handled in Transformation

### A. Implemented in dbt Staging (`feature/dbt-transformations`)
1. **Customer Deduplication & Standardization (`stg_customers.sql`):**
   - Trims whitespace on `first_name` and `last_name`, lowercases/trims `email`.
   - Uses `ROW_NUMBER() OVER (PARTITION BY COALESCE(NULLIF(LOWER(TRIM(email)), ''), customer_id::TEXT) ORDER BY updated_at DESC NULLS LAST, customer_id DESC)` and filters `rn = 1` to keep the latest record per email.
   - Replaces missing `email` with `'unknown_' || customer_id || '@placeholder.local'` and missing `phone` with `'N/A'`.
2. **Order Status Normalization (`stg_orders.sql`):**
   - Maps `'complete'`, `'completed'`, `'done'` (case-insensitive, trimmed) to `'completed'`, and normalizes `'cancelled'`, `'pending'`, `'shipped'` consistently.
3. **Invalid Order Item Filtering (`stg_order_items.sql`):**
   - Filters `WHERE quantity > 0` to exclude the 5 invalid quantity rows and computes `line_total = quantity * unit_price`.
4. **Invalid Product Cost Nullification (`stg_products.sql`):**
   - Converts `cost <= 0` (and `price < 0`) to `NULL` so invalid costs do not skew margin calculations.
5. **State Standardization (`stg_addresses.sql` + `seeds/state_mapping.csv`):**
   - Normalizes state names via `state_mapping` seed and `INITCAP(TRIM(city))`.
6. **Payment Status & Date Fallback (`stg_payments.sql`):**
   - Normalizes `payment_method` and `payment_status` (`'succeeded'`, `'failed'`, `'pending'`), and falls back to `COALESCE(paid_at, updated_at)` when payment timestamp is missing.

### B. QA Alignment Resolution (Verified)
During initial QA review, 6 column/schema mismatches were identified between `neondb.staging` and `dbt_retail/`. All 6 items were resolved on `feature/dbt-transformations` (`0856558`) and verified with `dbt seed` (`PASS=1`), `dbt run` (`PASS=12`), and `dbt test` (`PASS=14`):
1. `stg_products.sql`: aligned to `unit_price` and `cost_price`.
2. `stg_addresses.sql`: aligned to `address_line`.
3. `stg_payments.sql`: aligned to `payment_status` and `paid_at`.
4. `stg_payments.sql` / `schema.yml`: mapped `'successful'` and `'refunded'` consistently with `accepted_values`.
5. `dim_customer.sql`: deduplicated addresses to 1 per customer (`is_default DESC, address_id ASC`), preserving `310` unique `customer_id` rows.
6. `stg_order_items.sql`: computes `line_total` with `discount_pct` applied (`quantity * unit_price * (1 - COALESCE(discount_pct, 0) / 100.0)`).
