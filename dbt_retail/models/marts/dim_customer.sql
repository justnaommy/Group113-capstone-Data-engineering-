SELECT
    c.customer_id,
    c.first_name,
    c.last_name,
    c.email,
    c.phone,
    a.city,
    a.state_code,
    a.country,
    c.created_at
FROM {{ ref('stg_customers') }} c
LEFT JOIN {{ ref('stg_addresses') }} a
    ON c.customer_id = a.customer_id
