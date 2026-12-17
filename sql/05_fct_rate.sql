CREATE OR REPLACE TABLE fct_rate AS
SELECT
    rate_date,
    base_currency,
    currency AS currency_code,
    rate
FROM stg_kurs;