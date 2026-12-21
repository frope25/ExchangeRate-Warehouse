![CI](https://github.com/frope25/ExchangeRate-Warehouse/actions/workflows/ci.yml/badge.svg)

🇮🇩 [Baca dalam Bahasa Indonesia](#exchange-rate-data-warehouse-bahasa-indonesia)

# Exchange Rate Data Warehouse

A data warehouse built with DuckDB from the ECB's daily reference exchange rates, with USD as the base currency. The data comes from the data-collection project [Daily-ExchangeRate-Pipeline](https://github.com/frope25/Daily-ExchangeRate-Pipeline) and covers 30 currencies, 244 dates (31 December 2025 to 11 December 2026) and 7,077 rows. One command, `python build.py`, builds every data layer from scratch and then runs 11 data quality tests. GitHub Actions does the same on every push.

I built this project to practise data modelling, analytical SQL (window functions) and data testing.

## Key features

- **One-command pipeline and automatic CI:** `python build.py` builds DuckDB from scratch and runs 11 data quality tests (it exits with code `1` on failure), exactly as GitHub Actions does.
- **Clearly separated layers:** raw tables and the core model (`dim_date`, `dim_currency`, `fct_rate`) are `TABLE`s, while staging and the marts (`mart_rate_daily`, `mart_rate_idr`) are `VIEW`s.
- **TARGET business calendar built into the dimension:** `dim_date` flags weekends, TARGET closing days and active business days directly from `raw_target_closing_days`.
- **Time-series analytics and IDR cross rates:** it computes `prev_rate`, the daily percentage change, a 7-row moving average (`ma_7`) and `idr_per_unit`, using a `LEFT JOIN` so that missing rows stay detectable.
- **Defensive SQL decisions:** `NOT EXISTS` (avoiding the `NULL` trap of `NOT IN`) and the `DOUBLE` type so that decimal rates are not truncated.

## Data layers

| Layer | Objects | Purpose |
|---|---|---|
| Raw | `raw_kurs`, `raw_target_closing_days` | Untouched copies of the source files |
| Staging | `stg_kurs` | Renames columns and sets data types explicitly |
| Dimensions and facts | `dim_date`, `dim_currency`, `fct_rate` | Relational model: a calendar, a list of currencies, and one rate per currency per date |
| Marts | `mart_rate_daily`, `mart_rate_idr` | Analytical views: daily change, 7-business-day moving average, and cross rates to the rupiah |

Keeping the layers separate confines a mistake to one layer and makes it easier to trace where a number came from (data lineage).

## Schema, relationships and lineage

![ERD of the ExchangeRate warehouse](docs/erd.png)

### Grain, keys and main relationships

| Object | Type | Grain / uniqueness | Keys and main relationships |
|---|---|---|---|
| `raw_kurs` | TABLE | Copy of each source CSV row | — |
| `raw_target_closing_days` | TABLE | 1 row per TARGET closing day | `closing_date` (used by `dim_date` via `EXISTS`) |
| `stg_kurs` | VIEW | 1 row per source CSV row: `(rate_date, currency)` | columns `rate_date`, `base_currency`, `currency`, `rate` |
| `dim_date` | TABLE | 1 row per calendar date | PK `date_key`; holds `is_weekend`, `is_target_closing_day`, `is_business_day` |
| `dim_currency` | TABLE | 1 row per currency (30 rows) | PK `currency_code` (referenced by `fct_rate`) |
| `fct_rate` | TABLE | 1 row per `(rate_date, currency_code)`; `base_currency` is always USD | FK to `dim_date.date_key` and `dim_currency.currency_code` |
| `mart_rate_daily` | VIEW | 1 row per `(rate_date, currency_code)` | `prev_rate`, `daily_change_pct`, `ma_7` (window of the last 7 rows) |
| `mart_rate_idr` | VIEW | 1 row per `(rate_date, currency_code)` | `idr_per_unit` (`LEFT JOIN` to the `IDR` rate on each `rate_date`, plus `UNION ALL` for `USD`) |

Solid arrows in the diagram show data flow (how each object is built); dashed arrows show logical relationships and lookups (foreign keys, the closing-day lookup). The primary and foreign keys here are logical: the tables are created with `CREATE TABLE ... AS`, so DuckDB does not enforce them. The tests guard the fact table's grain, its referential integrity, and the uniqueness of each dimension's key.

## Project structure

```
ExchangeRate-Warehouse/
├── .github/workflows/ci.yml   # runs the build and tests on GitHub Actions
├── analysis/                  # analysis queries (run manually)
├── data/
│   ├── kurs.csv               # daily rates (copied from the first project)
│   └── target_closing_days.csv  # TARGET closing days 2026-2028 (source: ECB)
├── docs/
│   └── erd.png                # diagram of the data layers and relationships
├── sql/                       # 01 to 07: build all layers, in order
├── tests/                     # 11 tests: one query per file that looks for bad rows
├── build.py                   # runs sql/ and then tests/
└── requirements.txt
```

## How to run

You need Python 3.12 (the version used in CI; 3.11 is the minimum because of `duckdb==2.0.1`). Git is only needed for `git clone`.

```bash
git clone https://github.com/frope25/ExchangeRate-Warehouse.git
cd ExchangeRate-Warehouse
python3 -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python build.py
```

`build.py` creates `warehouse.duckdb` (not committed, since it can be rebuilt), runs every file in `sql/`, then every test in `tests/`. At the end you should see `9 tes: 9 lulus, 0 gagal` (11 tests: 11 passed, 0 failed). If a test fails, the script exits with code 1.

To run one of the analysis queries after a build:

```bash
python -c "import duckdb; print(duckdb.connect('warehouse.duckdb', read_only=True).sql(open('analysis/01_top_volatile_currencies.sql').read()))"
```

## Data quality

Each test is a single query that looks for bad rows; zero rows means it passes. The tests check that every TARGET business day has a rate, that fact rows are unique, that dates and currencies exist in the dimensions, that rates are valid, and that both marts stay consistent with the fact table.

To make sure a test can really fail, I break the data on purpose (mutation testing, done by hand), check that the right test fails, and then restore the data. GitHub Actions runs `build.py` on every push and pull request.

## Findings

Data period: 31 December 2025 to 11 December 2026.

- **Rupiah:** IDR per USD went from 16,716 to 18,391, about +10% (the rupiah weakened against the dollar). Among 29 currencies it ranks 6th by cumulative change (absolute value; TRY is first) but 24th by daily volatility (standard deviation of daily changes; BRL is first). In other words, it moved a long way in one direction with small daily swings.
- **Cross rates to the rupiah (11 December 2026):** 1 GBP ≈ Rp23,830, 1 CHF ≈ Rp21,404, 1 EUR ≈ Rp19,899, 1 USD = Rp18,391. A small per-unit value (1 JPY ≈ Rp114, 1 KRW ≈ Rp13.9) does not mean a weak currency, only a small unit.
- **BGN** appears only on 31 December 2025: Bulgaria adopted the euro on 1 January 2026 and the ECB removed the lev from its reference rates.
- **Completeness:** 248 business days minus 4 TARGET closing days (1 Jan, 3 Apr, 6 Apr, 1 May 2026) gives 244, which is the number of dates in the data.

## Design decisions

### 1. DuckDB instead of PostgreSQL

**Decision:** Use DuckDB as the data warehouse engine.

**Rationale:** DuckDB is an analytical database that runs inside the application process (for example Python or R), so it needs no separate server. It stores data by column and processes it in batches, whereas Postgres stores by row and suits transactional applications (OLTP). DuckDB installs with `pip` and reads CSV files directly through SQL, so anyone can run the project.

**Trade-off:** Postgres is far more common in industry, and DuckDB is not designed for many users running queries against the same database file at the same time.

### 2. Views for staging and marts, tables for raw, dimensions and facts

**Decision:** `stg_kurs` and both marts are VIEWs; the raw, dimension and fact objects are TABLEs.

**Rationale:** A view only stores a query, so it always follows its source, which suits light changes and data this small. A table stores the result, so it is stable and quick to read, which suits results used by many queries.

**Trade-off:** A view is recomputed every time it is read; with millions of rows or a dashboard on top, the marts should become tables. A table is only up to date after `build.py` runs again.

### 3. NOT EXISTS instead of NOT IN

**Decision:** Lookups for "what is missing" in the tests and dimensions use `NOT EXISTS`.

**Rationale:** If the subquery of a `NOT IN` contains even one `NULL`, the comparison becomes "unknown" for every row, so a test can return zero rows and pass while the data has gaps. `NOT EXISTS` is not affected.

**Trade-off:** Slightly longer syntax.

### 4. LEFT JOIN in `mart_rate_idr`

**Decision:** Cross rates to the rupiah are computed with a `LEFT JOIN` to the IDR rows.

**Rationale:** If the IDR rate is missing on some date, the source row stays in the result with a `NULL`, and the value test catches it. A mutation test proves it: deleting IDR on 2026-06-10 made the test fail with 28 rows.

**Trade-off:** Users of the mart may run into `NULL` values.

### 5. DOUBLE for rates

**Decision:** The `rate` column is a `DOUBLE`.

**Rationale:** The source values are decimal numbers with up to five decimals, and `DOUBLE` stores them without truncation. `CAST(... AS DECIMAL)` without a precision becomes `DECIMAL(18,3)` in DuckDB, which turns 0.79268 into 0.793 and would silently distort the daily changes.

**Trade-off:** `DOUBLE` is a binary floating-point number, so it is not ideal for money that must be exact. `DECIMAL(18,6)` would be the alternative.

### 6. Tests as SQL files, checked with mutation testing

**Decision:** Each test is one `SELECT` file in `tests/`.

**Rationale:** The tests live in Git and run automatically in `build.py` and CI; the build fails (exit code 1) if a test finds a bad row. Mutation testing confirms that each test can really fail, and it has caught several tests that were written wrongly.

**Trade-off:** The mutation checks are still manual, and a SQL error in one test file stops the whole build.

## Limitations

- **Only about a year of data** (31 Dec 2025 to 11 Dec 2026), so long-term trend analysis is not possible yet.
- **`data/kurs.csv` is copied by hand** from the first project, so the data does not refresh automatically.
- **The TARGET closing-day list ends in 2028** (matching the official ECB page). After that, the completeness test will fail on the first closing day that is not listed, until the list is updated.
- **The database is rebuilt from scratch** every time (not incremental). Fine for 7,077 rows, not for big data.
- **No scheduling**, and no validation of changes in the source schema.
- **CI only runs on push, pull request or manually**, not on a schedule, so changes in the source data would go unnoticed.

## License

MIT. See [LICENSE](LICENSE).

---
# Exchange Rate Data Warehouse (Bahasa Indonesia)

Data Warehouse berbasis DuckDB yang dibangun dari kurs referensi harian ECB dengan USD sebagai mata uang dasar. Data berasal dari project pengambilan data [Daily-ExchangeRate-Pipeline](https://github.com/frope25/Daily-ExchangeRate-Pipeline) dan mencakup 30 mata uang, 244 tanggal (31 Desember 2025 sampai 11 Desember 2026), dan 7.077 baris. Satu perintah, `python build.py`, membangun semua lapisan data dari awal lalu menjalankan 11 tes kualitas data. GitHub Actions menjalankan hal yang sama pada setiap push.

Project ini dibuat untuk belajar pemodelan data, SQL analitik (window function), dan pengujian data.

## Fitur Utama

- **Pipeline satu perintah & CI otomatis:** `python build.py` membangun DuckDB dari nol dan menjalankan 11 tes kualitas data (keluar dengan kode `1` jika gagal), selaras dengan GitHub Actions.
- **Pemisahan lapisan jelas:** Raw dan model inti (`dim_date`, `dim_currency`, `fct_rate`) berupa `TABLE`, sementara staging dan mart (`mart_rate_daily`, `mart_rate_idr`) berupa `VIEW`.
- **Kalender bisnis TARGET terbawa ke dimensi:** `dim_date` menandai akhir pekan, hari penutupan TARGET, dan hari kerja aktif langsung dari `raw_target_closing_days`.
- **Analitik deret waktu & kurs silang IDR:** Menghitung `prev_rate`, perubahan harian persentase, rata-rata bergerak 7 baris (`ma_7`), serta konversi `idr_per_unit` dengan penanganan `LEFT JOIN` agar baris hilang tetap terdeteksi.
- **Keputusan SQL defensif:** Memakai `NOT EXISTS` (menghindari jebakan `NULL` pada `NOT IN`) dan tipe `DOUBLE` agar presisi kurs desimal tidak terpotong.

## Lapisan data

| Lapisan | Objek | Fungsi |
|---|---|---|
| Raw | `raw_kurs`, `raw_target_closing_days` | Salinan dari file sumber, tidak diubah |
| Staging | `stg_kurs` | Mengganti nama kolom dan menetapkan tipe data secara eksplisit |
| Dimensi dan fakta | `dim_date`, `dim_currency`, `fct_rate` | Model relasional: kalender, daftar mata uang, dan kurs per tanggal per mata uang |
| Mart | `mart_rate_daily`, `mart_rate_idr` | Tabel analitik: perubahan harian, rata-rata bergerak 7 hari kerja, dan kurs silang ke rupiah |

Pemisahan lapisan dilakukan untuk mengisolasi kesalahan di satu lapisan dan mempermudah pelacakan asal sebuah angka (data lineage).

## Skema Relasi & Lineage

![ERD ExchangeRate Warehouse](docs/erd.png)

### Grain, Kunci & Relasi Utama

| Objek | Jenis | Grain / Keunikan | Kunci & Relasi Utama |
|---|---|---|---|
| `raw_kurs` | TABLE | Salinan baris CSV sumber | — |
| `raw_target_closing_days` | TABLE | 1 baris per hari tutup TARGET | `closing_date` (dipakai `dim_date` via `EXISTS`) |
| `stg_kurs` | VIEW | 1 baris per baris CSV sumber: `(rate_date, currency)` | kolom `rate_date`, `base_currency`, `currency`, `rate` |
| `dim_date` | TABLE | 1 baris per tanggal kalender | PK `date_key`; memuat `is_weekend`, `is_target_closing_day`, `is_business_day` |
| `dim_currency` | TABLE | 1 baris per mata uang (30 baris) | PK `currency_code` (referensi untuk `fct_rate`) |
| `fct_rate` | TABLE | 1 baris per `(rate_date, currency_code)` | FK ke `dim_date.date_key` & `dim_currency.currency_code` |
| `mart_rate_daily` | VIEW | 1 baris per `(rate_date, currency_code)` | `prev_rate`, `daily_change_pct`, `ma_7` (jendela 7 baris terakhir) |
| `mart_rate_idr` | VIEW | 1 baris per `(rate_date, currency_code)` | `idr_per_unit` (`LEFT JOIN` ke kurs `IDR` per `rate_date` + `UNION ALL` `USD`) |

Panah hitam pada diagram menunjukkan aliran data (cara tiap objek dibangun), panah putus-putus menunjukkan relasi logis dan pencarian (foreign key, pencarian hari penutupan). Kunci utama dan kunci asing di sini bersifat logis: tabel dibuat dengan `CREATE TABLE ... AS`, sehingga DuckDB tidak memaksakannya. Tes menjaga grain tabel fakta, integritas referensinya, dan keunikan kunci tiap dimensi.


## Struktur folder

```
ExchangeRate-Warehouse/
├── .github/workflows/ci.yml   # menjalankan build dan tes di GitHub Actions
├── analysis/                  # kueri analisis (dijalankan manual)
├── data/
│   ├── kurs.csv               # kurs harian (disalin dari project pertama)
│   └── target_closing_days.csv  # hari penutupan TARGET 2026-2028 (sumber: ECB)
├── docs/
│   └── erd.png                # diagram lapisan data dan relasi
├── sql/                       # 01 sampai 07: membangun semua lapisan, berurutan
├── tests/                     # 11 tes: satu kueri pencari baris bermasalah per file
├── build.py                   # menjalankan sql/ lalu tests/
└── requirements.txt
```

## Cara menjalankan

Prasyarat: Python 3.12 (versi yang dipakai di CI; minimal 3.11 karena `duckdb==2.0.1`). Git hanya dibutuhkan untuk `git clone`.

```bash
git clone https://github.com/frope25/ExchangeRate-Warehouse.git
cd ExchangeRate-Warehouse
python3 -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python build.py
```

`build.py` membuat file `warehouse.duckdb` (tidak di-commit karena bisa dibangun ulang), menjalankan semua file di `sql/`, lalu semua tes di `tests/`. Hasil yang diharapkan di akhir: `11 tes: 11 lulus, 0 gagal`. Jika ada tes gagal, program keluar dengan kode 1.

Untuk menjalankan salah satu kueri analisis setelah build:

```bash
python -c "import duckdb; print(duckdb.connect('warehouse.duckdb', read_only=True).sql(open('analysis/01_top_volatile_currencies.sql').read()))"
```

## Kualitas data

Tiap tes adalah satu kueri yang mencari baris bermasalah; hasil 0 baris berarti lulus. Yang diperiksa: kelengkapan hari kerja (tiap hari kerja TARGET punya kurs), keunikan baris fakta, integritas referensi (tanggal dan mata uang ada di dimensi), nilai kurs yang sehat, serta konsistensi jumlah baris dan nilai di kedua mart.

Tiap tes dibuktikan bisa gagal dengan merusak data secara sengaja (uji mutasi dan dilakukan manual), lalu dikembalikan. GitHub Actions menjalankan `build.py` pada setiap push dan pull request.

## Hasil analisis

Periode data: 31 Desember 2025 sampai 11 Desember 2026.

- **Rupiah:** kurs IDR per USD naik dari 16.716 menjadi 18.391 (sekitar +10%; rupiah melemah terhadap dolar). Rupiah menempati peringkat 6 dari 29 mata uang pada perubahan kumulatif (nilai mutlak, peringkat 1 adalah TRY), tetapi peringkat 24 dari 29 pada volatilitas harian (standar deviasi perubahan harian, peringkat 1 adalah BRL). Artinya rupiah bergerak jauh ke satu arah dengan goyangan harian yang kecil.
- **Kurs silang ke rupiah (11 Desember 2026):** 1 GBP ≈ Rp23.830, 1 CHF ≈ Rp21.404, 1 EUR ≈ Rp19.899, 1 USD = Rp18.391. Nilai per unit yang kecil (1 JPY ≈ Rp114, 1 KRW ≈ Rp13,9) bukan berarti mata uangnya lemah, melainkan satuannya kecil.
- **BGN** hanya ada pada 31 Desember 2025, karena Bulgaria memakai euro sejak 1 Januari 2026 dan ECB menghapus lev dari kurs referensinya.
- **Kelengkapan:** 248 hari kerja dikurangi 4 hari penutupan TARGET (1 Jan, 3 Apr, 6 Apr, 1 Mei 2026) sama dengan 244, jumlah tanggal di data.

## Keputusan desain

### 1. DuckDB, bukan PostgreSQL

**Keputusan:** Menggunakan DuckDB sebagai mesin Data Warehouse.

**Alasan:** DuckDB adalah database analitik yang berjalan di dalam proses aplikasi (misalnya Python atau R), sehingga tidak perlu server terpisah. Data disimpan per kolom dan diproses dalam batch, sedangkan Postgres menyimpan per baris dan lebih cocok untuk aplikasi transaksional (OLTP). DuckDB cukup dipasang dengan pip install dan bisa membaca CSV langsung lewat SQL, sehingga project mudah dijalankan siapa pun.

**Trade-Off:** Postgres jauh lebih umum di dunia kerja, dan DuckDB tidak dirancang untuk banyak pengguna yang mengeksekusi query ke file database yang sama pada waktu bersamaan.

### 2. View untuk staging dan mart, tabel untuk raw, dimensi, dan fakta

**Keputusan:** `stg_kurs` dan kedua mart berupa VIEW; tabel raw, dimensi, dan fakta berupa TABLE.

**Alasan:** View hanya menyimpan kueri, selalu mengikuti sumbernya, dan cocok untuk perubahan ringan serta data sekecil ini. Tabel menyimpan hasil, sehingga stabil dan cepat dibaca, cocok untuk hasil yang dipakai banyak kueri.

**Trade-Off:** View dihitung ulang setiap kali dibaca; jika datanya jutaan baris atau dipakai dashboard, mart sebaiknya dijadikan tabel. Tabel baru terbarui setelah build.py dijalankan lagi.

### 3. NOT EXISTS, bukan NOT IN

**Keputusan:** Pencarian "yang tidak ada" di tes dan dimensi memakai `NOT EXISTS`.

**Alasan:** Jika subkueri `NOT IN` berisi satu `NULL`, perbandingan menjadi "tidak diketahui" untuk semua baris, sehingga tes bisa mengembalikan 0 baris (lulus) padahal datanya bolong. `NOT EXISTS` tidak terpengaruh.

**Trade-Off:** Sintaksnya lebih panjang.

### 4. LEFT JOIN pada `mart_rate_idr`

**Keputusan:** Kurs ke rupiah dihitung dengan `LEFT JOIN` ke baris IDR.

**Alasan:** Jika kurs IDR hilang pada suatu tanggal, baris sumber tetap ada dengan nilai `NULL`, sehingga tes nilai sehat menangkapnya. Uji mutasi membuktikannya: menghapus IDR pada 2026-06-10 membuat tes gagal dengan 28 baris.

**Trade-Off:** Pengguna mart bisa menemukan nilai `NULL`.

### 5. DOUBLE untuk nilai kurs

**Keputusan:** Kolom `rate` bertipe `DOUBLE`.

**Alasan:** Nilai sumber berupa bilangan desimal hingga lima angka di belakang koma, dan `DOUBLE` menyimpannya tanpa terpotong. `CAST(... AS DECIMAL)` tanpa presisi di DuckDB menjadi `DECIMAL(18,3)` dan memotong 0,79268 menjadi 0,793, yang merusak perhitungan perubahan harian secara diam-diam.

**Trade-Off:** `DOUBLE` adalah bilangan biner, kurang cocok untuk jumlah uang yang harus persis. `DECIMAL(18,6)` alternatifnya jika dibutuhkan.

### 6. Tes sebagai file SQL, diuji dengan mutasi

**Keputusan:** Tiap tes berupa satu file `SELECT` di `tests/`.

**Alasan:** Tes ikut tersimpan di Git dan dijalankan otomatis oleh `build.py` dan CI; build gagal (kode 1) jika ada tes yang menemukan baris bermasalah. Uji mutasi memastikan tiap tes benar-benar bisa gagal, dan cara ini menangkap beberapa tes yang salah tulis.

**Trade-Off:** Uji mutasi masih manual, dan SQL yang error di satu file tes menghentikan seluruh build.

## Keterbatasan

- **Data hanya sekitar setahun** (31 Des 2025 sampai 11 Des 2026), sehingga analisis tren jangka panjang belum bisa.
- **`data/kurs.csv` disalin manual** dari project pertama, jadi data belum terbarui otomatis.
- **Daftar hari penutupan TARGET berakhir di 2028** (sesuai halaman resmi ECB). Setelah itu tes kelengkapan akan gagal pada hari penutupan pertama yang tidak tercantum, sampai daftar diperbarui.
- **Database dibangun ulang dari nol** setiap kali (belum inkremental). Tidak masalah pada 7.077 baris, tetapi tidak cocok untuk data besar.
- **Tidak ada penjadwalan** dan tidak ada validasi terhadap perubahan skema sumber.
- **CI hanya berjalan saat push, pull request, atau manual**, bukan terjadwal, sehingga perubahan pada sumber data tidak terpantau.

## Lisensi

MIT. Lihat [LICENSE](LICENSE).
