CREATE OR REPLACE TABLE raw_kurs AS SELECT * FROM 'data/kurs.csv';

CREATE OR REPLACE TABLE raw_target_closing_days AS SELECT * FROM 'data/target_closing_days.csv';