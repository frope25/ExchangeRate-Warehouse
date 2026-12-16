CREATE OR REPLACE TABLE dim_date AS
WITH kalender AS (
    SELECT CAST(g AS DATE) AS date_key
    FROM generate_series(
        (SELECT MIN(rate_date) FROM stg_kurs),
        (SELECT MAX(rate_date) FROM stg_kurs),
        INTERVAL 1 DAY) AS t(g)
)
SELECT
    date_key,
    year(date_key) AS year,
    month(date_key) AS month,
    isodow(date_key) AS iso_weekday,
    isodow(date_key) >= 6 AS is_weekend,
    EXISTS (
        SELECT 1 FROM raw_target_closing_days c WHERE c.closing_date = date_key
    ) AS is_target_closing_day,
    isodow(date_key) < 6
        AND NOT EXISTS (
            SELECT 1 FROM raw_target_closing_days c WHERE c.closing_date = date_key
        ) AS is_business_day
FROM kalender;