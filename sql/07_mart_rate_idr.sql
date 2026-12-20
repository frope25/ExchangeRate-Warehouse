CREATE OR REPLACE VIEW mart_rate_idr AS
WITH idr AS (
    SELECT rate_date, rate AS idr_per_usd
    FROM fct_rate
    WHERE currency_code = 'IDR'
)
SELECT
    f.rate_date,
    f.currency_code,
    idr.idr_per_usd / f.rate AS idr_per_unit
FROM fct_rate f
LEFT JOIN idr ON f.rate_date = idr.rate_date
WHERE f.currency_code <> 'IDR'

UNION ALL
SELECT rate_date, 'USD', idr_per_usd FROM idr;

