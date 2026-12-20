SELECT a, b
FROM (
    SELECT (SELECT COUNT(*) FROM mart_rate_idr WHERE currency_code <> 'USD') AS a,
           (SELECT COUNT(*) FROM fct_rate WHERE currency_code <> 'IDR') AS b
)
WHERE a <> b;