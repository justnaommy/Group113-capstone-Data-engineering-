SELECT
    order_item_id,
    order_id,
    product_id,
    quantity,
    unit_price,
    (quantity * unit_price) AS line_total,
    updated_at
FROM {{ source('retail_raw', 'order_items') }}
WHERE quantity > 0
