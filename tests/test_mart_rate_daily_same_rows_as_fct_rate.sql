SELECT a, b
FROM (
    SELECT (SELECT COUNT(*) FROM mart_rate_daily) AS a,
           (SELECT COUNT(*) FROM fct_rate) AS b
)
WHERE a <> b;