import duckdb
from pathlib import Path


DIR = sorted(Path("sql").glob("*.sql"))

for file in DIR:
    print(f"Menjalankan {file}...")
    teks_sql = file.read_text()
    
    con = duckdb.connect("warehouse.duckdb")
    con.execute(teks_sql)

print(con.sql("SELECT COUNT(*) FROM stg_kurs"))