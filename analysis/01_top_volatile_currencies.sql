SELECT
    currency_code,
    STDDEV(daily_change_pct) AS volatility_pct,
    COUNT(daily_change_pct) AS n_days
FROM mart_rate_daily
GROUP BY currency_code
HAVING COUNT(daily_change_pct) > 0
ORDER BY volatility_pct DESC
LIMIT 5;