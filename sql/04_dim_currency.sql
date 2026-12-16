CREATE OR REPLACE TABLE dim_currency AS
SELECT
    currency AS currency_code,
    MIN(rate_date) AS first_rate_date,
    MAX(rate_date) AS last_rate_date,
    COUNT(*) AS rate_count,
    MAX(rate_date) = (SELECT MAX(rate_date) from stg_kurs) AS is_active
FROM stg_kurs
GROUP BY currency;