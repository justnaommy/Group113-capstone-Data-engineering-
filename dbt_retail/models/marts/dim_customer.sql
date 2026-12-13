WITH latest_address AS (
    SELECT
        customer_id,
        street_address,
        city,
        state_code,
        postal_code,
        country,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY updated_at DESC NULLS LAST, address_id DESC
        ) AS rn
    FROM {{ ref('stg_addresses') }}
)
SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    c.email,
    c.phone,
    a.street_address,
    a.city,
    a.state_code,
    a.postal_code,
    a.country,
    c.created_at
FROM {{ ref('stg_customers') }} c
LEFT JOIN latest_address a
    ON c.customer_id = a.customer_id
    AND a.rn = 1
