import duckdb
from pathlib import Path


sql_files = sorted(Path("sql").glob("*.sql"))

if not sql_files:
    raise SystemExit("Tidak ada file .sql di folder sql/")

with duckdb.connect("warehouse.duckdb") as con:
    for file in sql_files:
        print(f"Menjalankan {file}...")
        con.execute(file.read_text())

    print(con.sql("SELECT COUNT(*) FROM raw_target_closing_days"))
    print(con.sql("DESCRIBE raw_target_closing_days"))
    print(con.sql("SELECT * FROM dim_date"))
    print(con.sql("SELECT COUNT(*) FROM dim_date"))
    print(con.sql("SELECT COUNT(*) FROM dim_date WHERE is_business_day = true"))
    print(con.sql("SELECT COUNT(*) FROM dim_date WHERE is_target_closing_day = true"))
    print(con.sql("SELECT COUNT(*) FROM dim_date WHERE is_weekend = true"))
    print(con.sql("SELECT * FROM dim_date WHERE date_key = '2026-01-01'"))
    print(con.sql("SELECT * FROM dim_date WHERE date_key = '2026-01-02'"))
    print(con.sql("""
        SELECT d.date_key
        FROM dim_date d
        WHERE d.is_business_day
        AND NOT EXISTS (
            SELECT 1 FROM stg_kurs s WHERE s.rate_date = d.date_key
        );
    """))


