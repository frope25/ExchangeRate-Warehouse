import duckdb
from pathlib import Path


sql_files = sorted(Path("sql").glob("*.sql"))

if not sql_files:
    raise SystemExit("Tidak ada file .sql di folder sql/")

with duckdb.connect("warehouse.duckdb") as con:
    for file in sql_files:
        print(f"Menjalankan {file}...")
        con.execute(file.read_text())

    
