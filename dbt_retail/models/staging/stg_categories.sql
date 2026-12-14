SELECT
    category_id,
    INITCAP(TRIM(category_name)) AS category_name,
    updated_at
FROM {{ source('retail_raw', 'categories') }}
