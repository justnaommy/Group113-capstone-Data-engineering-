SELECT
    p.payment_id,
    p.order_id,
    o.customer_id,
    TO_CHAR(p.paid_at::DATE, 'YYYYMMDD')::INT AS payment_date_key,
    p.paid_at,
    p.payment_method,
    p.payment_status,
    p.amount,
    p.updated_at
FROM {{ ref('stg_payments') }} p
INNER JOIN {{ ref('stg_orders') }} o
    ON p.order_id = o.order_id
