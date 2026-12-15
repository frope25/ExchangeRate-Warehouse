CREATE OR REPLACE VIEW stg_kurs AS 
    SELECT CAST(tanggal AS DATE) AS rate_date, base as base_currency, mata_uang AS currency, CAST(nilai AS DOUBLE) AS rate
    FROM raw_kurs;