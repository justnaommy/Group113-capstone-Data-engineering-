-- Standardizes payment statuses and falls back to updated_at if payment_date is missing.
SELECT
    payment_id,
    order_id,
    LOWER(TRIM(payment_method)) AS payment_method,
    amount,
    CASE
        WHEN LOWER(TRIM(status)) IN ('success', 'succeeded', 'completed', 'paid') THEN 'succeeded'
        WHEN LOWER(TRIM(status)) IN ('fail', 'failed', 'declined') THEN 'failed'
        WHEN LOWER(TRIM(status)) IN ('pending', 'processing') THEN 'pending'
        ELSE LOWER(TRIM(status))
    END AS payment_status,
    COALESCE(payment_date, updated_at) AS payment_date,
    updated_at
FROM {{ source('retail_raw', 'payments') }}
