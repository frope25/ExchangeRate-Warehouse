SELECT currency_code, COUNT(*) AS jumlah
FROM dim_currency
GROUP BY currency_code
HAVING COUNT(*) > 1;