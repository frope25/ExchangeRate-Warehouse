SELECT rate_date, base_currency, currency_code, COUNT(*) AS jumlah
FROM fct_rate
GROUP BY rate_date, base_currency, currency_code
HAVING COUNT(*) > 1;