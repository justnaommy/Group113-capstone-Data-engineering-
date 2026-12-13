-- Deduplicates customers by email (keeps most recently updated record)
-- and standardizes missing emails/phones.
WITH ranked AS (
    SELECT
        customer_id,
        TRIM(first_name) AS first_name,
        TRIM(last_name) AS last_name,
        NULLIF(LOWER(TRIM(email)), '') AS email,
        NULLIF(TRIM(phone), '') AS phone,
        created_at,
        updated_at,
        ROW_NUMBER() OVER (
            PARTITION BY COALESCE(NULLIF(LOWER(TRIM(email)), ''), customer_id::TEXT)
            ORDER BY updated_at DESC NULLS LAST, customer_id DESC
        ) AS rn
    FROM {{ source('retail_raw', 'customers') }}
)
SELECT
    customer_id,
    first_name,
    last_name,
    COALESCE(email, 'unknown_' || customer_id || '@placeholder.local') AS email,
    COALESCE(phone, 'N/A') AS phone,
    created_at,
    updated_at
FROM ranked
WHERE rn = 1
