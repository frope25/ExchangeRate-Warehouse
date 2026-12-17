SELECT f.rate_date
FROM fct_rate f
WHERE NOT EXISTS (
    SELECT 1 FROM dim_date d WHERE d.date_key = f.rate_date
);