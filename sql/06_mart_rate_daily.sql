CREATE OR REPLACE VIEW mart_rate_daily AS
WITH rate_history AS (
    SELECT
        rate_date, currency_code, rate,
        LAG(rate) OVER (
            PARTITION BY currency_code
            ORDER BY rate_date
        ) AS prev_rate
    FROM fct_rate
),
rate_window AS (
    SELECT 
        rate_date,
        currency_code,
        rate,
        prev_rate,
        (rate - prev_rate) / prev_rate * 100 AS daily_change_pct,
        COUNT(*) OVER w AS window_count,
        AVG(rate) OVER w AS avg_rate_7
    FROM rate_history
    WINDOW w AS (
        PARTITION BY currency_code
        ORDER BY rate_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW 
    )
)
SELECT 
    rate_date,
    currency_code, 
    rate, 
    prev_rate,
    daily_change_pct,
    CASE WHEN window_count = 7 THEN avg_rate_7 END AS ma_7
FROM rate_window;

SELECT
    currency_code,
    STDDEV(daily_change_pct) AS volatility_pct,
    COUNT(daily_change_pct) AS n_days
FROM mart_rate_daily
GROUP BY currency_code
HAVING COUNT(daily_change_pct) > 0
ORDER BY volatility_pct DESC
LIMIT 5;