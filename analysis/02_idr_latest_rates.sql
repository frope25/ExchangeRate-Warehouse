SELECT * FROM mart_rate_idr
WHERE rate_date = (SELECT MAX(rate_date) FROM mart_rate_idr) 
ORDER BY idr_per_unit DESC