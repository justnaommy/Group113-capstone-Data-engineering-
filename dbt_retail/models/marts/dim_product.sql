SELECT
    p.product_id,
    p.product_name,
    p.category_id,
    c.category_name,
    p.unit_price,
    p.cost_price
FROM {{ ref('stg_products') }} p
LEFT JOIN {{ ref('stg_categories') }} c
    ON p.category_id = c.category_id
