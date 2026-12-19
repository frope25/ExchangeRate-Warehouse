SELECT 
    prev_rate,
    daily_change_pct
FROM mart_rate_daily
WHERE prev_rate IS NOT NULL AND daily_change_pct IS NULL;