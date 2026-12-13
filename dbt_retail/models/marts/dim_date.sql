WITH date_spine AS (
    SELECT generate_series(
        '2020-01-01'::DATE,
        '2030-12-31'::DATE,
        '1 day'::INTERVAL
    )::DATE AS date_day
)
SELECT
    TO_CHAR(date_day, 'YYYYMMDD')::INT AS date_key,
    date_day AS full_date,
    EXTRACT(YEAR FROM date_day)::INT AS year,
    EXTRACT(QUARTER FROM date_day)::INT AS quarter,
    EXTRACT(MONTH FROM date_day)::INT AS month,
    TO_CHAR(date_day, 'Month') AS month_name,
    EXTRACT(DAY FROM date_day)::INT AS day_of_month,
    EXTRACT(ISODOW FROM date_day)::INT AS day_of_week,
    CASE WHEN EXTRACT(ISODOW FROM date_day) IN (6, 7) THEN TRUE ELSE FALSE END AS is_weekend
FROM date_spine
