WITH cleaned AS (
    SELECT
        customer_id,
        TRIM(first_name) AS first_name,
        TRIM(last_name) AS last_name,
        NULLIF(LOWER(TRIM(email)), '') AS clean_email,
        NULLIF(TRIM(phone), '') AS phone,
        created_at,
        updated_at,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY updated_at DESC NULLS LAST
        ) AS id_rn
    FROM {{ source('retail_raw', 'customers') }}
),
deduped AS (
    SELECT
        *,
        COUNT(*) OVER (PARTITION BY clean_email) AS email_count
    FROM cleaned
    WHERE id_rn = 1
)
SELECT
    customer_id,
    first_name,
    last_name,
    COALESCE(clean_email, 'unknown_' || customer_id || '@placeholder.local') AS email,
    COALESCE(phone, 'N/A') AS phone,
    CASE WHEN clean_email IS NOT NULL AND email_count > 1 THEN TRUE ELSE FALSE END AS is_duplicate_email,
    created_at,
    updated_at
FROM deduped
