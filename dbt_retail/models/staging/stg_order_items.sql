WITH base AS (
    SELECT
        order_item_id,
        order_id,
        product_id,
        quantity,
        unit_price,
        COALESCE(discount_pct, 0) AS raw_discount_pct,
        CASE
            WHEN COALESCE(discount_pct, 0) > 1 THEN COALESCE(discount_pct, 0) / 100.0
            ELSE COALESCE(discount_pct, 0)
        END AS discount_rate,
        updated_at
    FROM {{ source('retail_raw', 'order_items') }}
    WHERE quantity > 0
)
SELECT
    order_item_id,
    order_id,
    product_id,
    quantity,
    unit_price,
    raw_discount_pct AS discount_pct,
    ROUND((quantity * unit_price * (1 - discount_rate))::NUMERIC, 2) AS line_total,
    updated_at
FROM base
