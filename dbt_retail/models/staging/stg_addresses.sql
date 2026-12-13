-- Standardizes state codes using the state_mapping seed file.
SELECT
    a.address_id,
    a.customer_id,
    TRIM(a.street_address) AS street_address,
    INITCAP(TRIM(a.city)) AS city,
    COALESCE(s.state_code, UPPER(TRIM(a.state))) AS state_code,
    TRIM(a.postal_code) AS postal_code,
    UPPER(TRIM(a.country)) AS country,
    a.updated_at
FROM {{ source('retail_raw', 'addresses') }} a
LEFT JOIN {{ ref('state_mapping') }} s
    ON LOWER(TRIM(a.state)) = s.raw_state
