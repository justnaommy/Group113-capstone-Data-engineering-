-- Standardizes inconsistent order statuses (e.g., completed, Completed, COMPLETE).
SELECT
    order_id,
    customer_id,
    order_date,
    CASE
        WHEN LOWER(TRIM(status)) IN ('complete', 'completed', 'done') THEN 'completed'
        WHEN LOWER(TRIM(status)) IN ('cancel', 'cancelled', 'canceled') THEN 'cancelled'
        WHEN LOWER(TRIM(status)) IN ('pending', 'processing') THEN 'pending'
        WHEN LOWER(TRIM(status)) IN ('shipped', 'delivered') THEN 'shipped'
        ELSE LOWER(TRIM(status))
    END AS order_status,
    total_amount,
    updated_at
FROM {{ source('retail_raw', 'orders') }}
