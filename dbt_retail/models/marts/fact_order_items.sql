{{
    config(
        materialized='incremental',
        unique_key='order_item_id'
    )
}}

SELECT
    oi.order_item_id,
    oi.order_id,
    o.customer_id,
    oi.product_id,
    TO_CHAR(o.order_date::DATE, 'YYYYMMDD')::INT AS order_date_key,
    o.order_date,
    o.order_status,
    oi.quantity,
    oi.unit_price,
    oi.discount_pct,
    oi.line_total,
    oi.updated_at
FROM {{ ref('stg_order_items') }} oi
INNER JOIN {{ ref('stg_orders') }} o
    ON oi.order_id = o.order_id

{% if is_incremental() %}
WHERE oi.updated_at > (SELECT COALESCE(MAX(updated_at), '1900-01-01') FROM {{ this }})
{% endif %}
