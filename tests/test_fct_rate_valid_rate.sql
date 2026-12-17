SELECT rate_date, base_currency, currency_code, rate
FROM fct_rate
WHERE rate IS NULL OR rate <= 0;