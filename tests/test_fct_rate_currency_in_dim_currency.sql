SELECT f.currency_code
FROM fct_rate f
WHERE NOT EXISTS (
    SELECT 1 FROM dim_currency c WHERE c.currency_code = f.currency_code
);