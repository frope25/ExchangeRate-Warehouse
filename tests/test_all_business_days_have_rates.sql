SELECT d.date_key
FROM dim_date d
WHERE d.is_business_day
  AND NOT EXISTS (
      SELECT 1 FROM fct_rate f WHERE f.rate_date = d.date_key
  );