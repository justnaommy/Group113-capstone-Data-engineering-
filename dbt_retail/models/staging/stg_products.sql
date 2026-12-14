SELECT
    product_id,
    category_id,
    TRIM(product_name) AS product_name,
    CASE WHEN unit_price < 0 THEN NULL ELSE unit_price END AS unit_price,
    CASE WHEN cost_price <= 0 THEN NULL ELSE cost_price END AS cost_price,
    updated_at
FROM {{ source('retail_raw', 'products') }}
