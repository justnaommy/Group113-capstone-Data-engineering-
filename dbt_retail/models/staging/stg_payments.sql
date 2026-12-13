SELECT
    payment_id,
    order_id,
    LOWER(TRIM(payment_method)) AS payment_method,
    amount,
    CASE
        WHEN LOWER(TRIM(payment_status)) IN ('success', 'succeeded', 'successful', 'completed', 'paid') THEN 'successful'
        WHEN LOWER(TRIM(payment_status)) IN ('refund', 'refunded') THEN 'refunded'
        WHEN LOWER(TRIM(payment_status)) IN ('fail', 'failed', 'declined') THEN 'failed'
        WHEN LOWER(TRIM(payment_status)) IN ('pending', 'processing') THEN 'pending'
        ELSE LOWER(TRIM(payment_status))
    END AS payment_status,
    COALESCE(paid_at, updated_at) AS paid_at,
    updated_at
FROM {{ source('retail_raw', 'payments') }}
