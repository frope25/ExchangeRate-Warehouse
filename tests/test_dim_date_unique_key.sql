SELECT date_key, COUNT(*) AS jumlah
FROM dim_date
GROUP BY date_key
HAVING COUNT(*) > 1;

