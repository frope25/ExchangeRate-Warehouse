import duckdb
from pathlib import Path
import sys


sql_files = sorted(Path("sql").glob("*.sql"))
test_files = sorted(Path("tests").glob("*.sql"))

if not sql_files:
    raise SystemExit("Tidak ada file .sql di folder sql/")

if not test_files:
    raise SystemExit("Tidak ada file tes di folder tests/")

with duckdb.connect("warehouse.duckdb") as con:
    for file in sql_files:
        print(f"Menjalankan {file}...")
        con.execute(file.read_text())

    lulus = 0
    gagal = 0
    for file in test_files:
        rows = con.execute(file.read_text()).fetchall()
        if not rows:
            print(f"LULUS {file.name}")
            lulus += 1
        else:
            print(f"GAGAL {file.name}: {len(rows)} baris bermasalah")
            for row in rows[:5]:
                print(row)
            gagal += 1

    print(f"{len(test_files)} tes: {lulus} lulus, {gagal} gagal")
    if gagal:
        sys.exit(1)
