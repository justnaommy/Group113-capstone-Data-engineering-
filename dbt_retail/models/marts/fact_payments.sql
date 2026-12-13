SELECT
    p.payment_id,
    p.order_id,
    o.customer_id,
    TO_CHAR(p.payment_date::DATE, 'YYYYMMDD')::INT AS payment_date_key,
    p.payment_date,
    p.payment_method,
    p.payment_status,
    p.amount,
    p.updated_at
FROM {{ ref('stg_payments') }} p
INNER JOIN {{ ref('stg_orders') }} o
    ON p.order_id = o.order_id
