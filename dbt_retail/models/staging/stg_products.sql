-- Flags or nullifies invalid (<= 0) product costs.
SELECT
    product_id,
    category_id,
    TRIM(product_name) AS product_name,
    CASE WHEN price < 0 THEN NULL ELSE price END AS price,
    CASE WHEN cost <= 0 THEN NULL ELSE cost END AS cost,
    updated_at
FROM {{ source('retail_raw', 'products') }}
