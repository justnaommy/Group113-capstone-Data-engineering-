-- ============================================================================
-- Online Retail Data Platform — Business Analysis Queries (Analytics Schema)
-- ============================================================================
-- Target models (built by dbt in schema `analytics`):
--   - analytics.fact_order_items
--   - analytics.fact_payments
--   - analytics.dim_customer
--   - analytics.dim_product
--   - analytics.dim_date
--
-- Note on avoiding double-counting:
--   * Revenue queries aggregate `line_total` from `fact_order_items` (line-item
--     grain) for `order_status = 'completed'`, never joining `fact_payments`.
--   * Payment success rate aggregates `fact_payments` directly (payment grain),
--     never joining `fact_order_items` (which has multiple rows per order).
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. What is the monthly revenue, and how does it compare with the previous month?
-- ----------------------------------------------------------------------------
WITH monthly_revenue AS (
    SELECT
        d.year,
        d.month,
        TRIM(d.month_name) AS month_name,
        DATE_TRUNC('month', d.full_date)::DATE AS month_start,
        ROUND(SUM(f.line_total), 2) AS total_revenue
    FROM analytics.fact_order_items f
    INNER JOIN analytics.dim_date d
        ON f.order_date_key = d.date_key
    WHERE f.order_status = 'completed'
    GROUP BY d.year, d.month, TRIM(d.month_name), DATE_TRUNC('month', d.full_date)::DATE
),
revenue_with_lag AS (
    SELECT
        month_start,
        year,
        month,
        month_name,
        total_revenue,
        LAG(total_revenue) OVER (ORDER BY month_start) AS previous_month_revenue
    FROM monthly_revenue
)
SELECT
    month_start,
    year,
    month_name,
    total_revenue,
    previous_month_revenue,
    ROUND(total_revenue - previous_month_revenue, 2) AS revenue_change,
    ROUND(
        ((total_revenue - previous_month_revenue) / NULLIF(previous_month_revenue, 0)) * 100,
        2
    ) AS mom_growth_pct
FROM revenue_with_lag
ORDER BY month_start;
-- Interpretation: Tracks month-over-month completed revenue momentum and highlights seasonal spikes or drops compared to the prior month.


-- ----------------------------------------------------------------------------
-- 2. What are the top 5 products by revenue within each category?
-- ----------------------------------------------------------------------------
WITH product_revenue AS (
    SELECT
        p.category_name,
        p.product_id,
        p.product_name,
        ROUND(SUM(f.line_total), 2) AS total_revenue,
        SUM(f.quantity) AS total_units_sold
    FROM analytics.fact_order_items f
    INNER JOIN analytics.dim_product p
        ON f.product_id = p.product_id
    WHERE f.order_status = 'completed'
    GROUP BY p.category_name, p.product_id, p.product_name
),
ranked_products AS (
    SELECT
        category_name,
        product_id,
        product_name,
        total_revenue,
        total_units_sold,
        DENSE_RANK() OVER (
            PARTITION BY category_name
            ORDER BY total_revenue DESC
        ) AS category_rank
    FROM product_revenue
)
SELECT
    category_name,
    category_rank,
    product_id,
    product_name,
    total_units_sold,
    total_revenue
FROM ranked_products
WHERE category_rank <= 5
ORDER BY category_name, category_rank, product_name;
-- Interpretation: Identifies the top 5 revenue-generating products per category to guide inventory prioritization and targeted promotions.


-- ----------------------------------------------------------------------------
-- 3. What is each customer's lifetime value, and which tier (Gold, Silver, Bronze) are they in?
-- ----------------------------------------------------------------------------
WITH customer_ltv AS (
    SELECT
        c.customer_id,
        c.first_name || ' ' || c.last_name AS customer_name,
        c.email,
        c.city,
        c.state_code,
        COUNT(DISTINCT f.order_id) AS completed_orders,
        ROUND(COALESCE(SUM(f.line_total), 0), 2) AS lifetime_value
    FROM analytics.dim_customer c
    LEFT JOIN analytics.fact_order_items f
        ON c.customer_id = f.customer_id
        AND f.order_status = 'completed'
    GROUP BY c.customer_id, c.first_name, c.last_name, c.email, c.city, c.state_code
),
tiered_customers AS (
    SELECT
        customer_id,
        customer_name,
        email,
        city,
        state_code,
        completed_orders,
        lifetime_value,
        NTILE(3) OVER (ORDER BY lifetime_value DESC) AS spend_tier_bucket
    FROM customer_ltv
)
SELECT
    customer_id,
    customer_name,
    email,
    city,
    state_code,
    completed_orders,
    lifetime_value,
    CASE spend_tier_bucket
        WHEN 1 THEN 'Gold'
        WHEN 2 THEN 'Silver'
        ELSE 'Bronze'
    END AS customer_tier
FROM tiered_customers
ORDER BY lifetime_value DESC, customer_id;
-- Interpretation: Segments customers into Gold (top third), Silver (middle third), and Bronze (bottom third) by completed lifetime spend for loyalty and retention campaigns.


-- ----------------------------------------------------------------------------
-- 4. What is the payment success rate by payment method?
-- ----------------------------------------------------------------------------
SELECT
    payment_method,
    COUNT(*) AS total_attempts,
    COUNT(*) FILTER (WHERE payment_status IN ('succeeded', 'successful')) AS successful_payments,
    COUNT(*) FILTER (WHERE payment_status = 'failed') AS failed_payments,
    COUNT(*) FILTER (WHERE payment_status = 'pending') AS pending_payments,
    ROUND(
        (COUNT(*) FILTER (WHERE payment_status IN ('succeeded', 'successful'))::NUMERIC / NULLIF(COUNT(*), 0)) * 100,
        2
    ) AS success_rate_pct,
    ROUND(SUM(CASE WHEN payment_status IN ('succeeded', 'successful') THEN amount ELSE 0 END), 2) AS successful_amount
FROM analytics.fact_payments
GROUP BY payment_method
ORDER BY success_rate_pct DESC, total_attempts DESC;
-- Interpretation: Measures checkout reliability across payment methods so engineering and finance can investigate channels with high failure rates.


-- ----------------------------------------------------------------------------
-- 5. How many customers are new versus returning each month?
-- ----------------------------------------------------------------------------
WITH customer_first_order AS (
    SELECT
        customer_id,
        MIN(DATE_TRUNC('month', order_date)::DATE) AS first_order_month
    FROM analytics.fact_order_items
    WHERE order_status = 'completed'
    GROUP BY customer_id
),
monthly_customer_activity AS (
    SELECT DISTINCT
        f.customer_id,
        DATE_TRUNC('month', f.order_date)::DATE AS activity_month,
        cfo.first_order_month
    FROM analytics.fact_order_items f
    INNER JOIN customer_first_order cfo
        ON f.customer_id = cfo.customer_id
    WHERE f.order_status = 'completed'
)
SELECT
    activity_month,
    COUNT(DISTINCT customer_id) AS total_active_customers,
    COUNT(DISTINCT customer_id) FILTER (WHERE activity_month = first_order_month) AS new_customers,
    COUNT(DISTINCT customer_id) FILTER (WHERE activity_month > first_order_month) AS returning_customers,
    ROUND(
        (COUNT(DISTINCT customer_id) FILTER (WHERE activity_month > first_order_month)::NUMERIC
         / NULLIF(COUNT(DISTINCT customer_id), 0)) * 100,
        2
    ) AS returning_share_pct
FROM monthly_customer_activity
GROUP BY activity_month
ORDER BY activity_month;
-- Interpretation: Shows whether monthly growth is driven by new customer acquisition or repeat purchases from existing customers.
