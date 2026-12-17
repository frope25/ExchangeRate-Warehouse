CREATE OR REPLACE TABLE fct_rate AS
SELECT
    rate_date,
    base_currency,
    currency AS currency_code,
    rate
FROM stg_kurs
WHERE rate_date <> DATE '2026-06-10';