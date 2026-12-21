![CI](https://github.com/frope25/ExchangeRate-Warehouse/actions/workflows/ci.yml/badge.svg)

# Exchange Rate Data Warehouse

Data Warehouse berbasis DuckDB yang dibangun dari kurs referensi harian ECB dengan USD sebagai mata uang dasar. Data berasal dari project pengambilan data [Daily-ExchangeRate-Pipeline](https://github.com/frope25/Daily-ExchangeRate-Pipeline) dan mencakup 30 mata uang, 244 tanggal (31 Desember 2025 sampai 11 Desember 2026), dan 7.077 baris. Satu perintah, `python build.py`, membangun semua lapisan data dari awal lalu menjalankan 9 tes kualitas data. GitHub Actions menjalankan hal yang sama pada setiap push.

Project ini dibuat untuk belajar pemodelan data, SQL analitik (window function), dan pengujian data.

## Fitur Utama

- **Pipeline satu perintah & CI otomatis:** `python build.py` membangun DuckDB dari nol dan menjalankan 9 tes kualitas data (keluar dengan kode `1` jika gagal), selaras dengan GitHub Actions.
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
| `stg_kurs` | VIEW | 1 baris per kurs terstandar* | `rate_date`, `base_currency`, `currency`, `rate` |
| `dim_date` | TABLE | 1 baris per tanggal kalender | PK `date_key`; memuat `is_weekend`, `is_target_closing_day`, `is_business_day` |
| `dim_currency` | TABLE | 1 baris per mata uang* | PK `currency_code` (referensi untuk `fct_rate`) |
| `fct_rate` | TABLE | 1 baris per `(rate_date, currency_code)` | FK ke `dim_date.date_key` & `dim_currency.currency_code` |
| `mart_rate_daily` | VIEW | 1 baris per `(rate_date, currency_code)` | `prev_rate`, `daily_change_pct`, `ma_7` (jendela 7 baris terakhir) |
| `mart_rate_idr` | VIEW | 1 baris per `(rate_date, currency_code)` | `idr_per_unit` (`LEFT JOIN` ke kurs `IDR` per `rate_date` + `UNION ALL` `USD`) |


## Struktur folder

```
ExchangeRate-Warehouse/
├── .github/workflows/ci.yml   # menjalankan build dan tes di GitHub Actions
├── analysis/                  # kueri analisis (dijalankan manual)
├── data/
│   ├── kurs.csv               # kurs harian (disalin dari project pertama)
│   └── target_closing_days.csv  # hari penutupan TARGET 2026-2028 (sumber: ECB)
├── sql/                       # 01 sampai 07: membangun semua lapisan, berurutan
├── tests/                     # 9 tes: satu kueri pencari baris bermasalah per file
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

`build.py` membuat file `warehouse.duckdb` (tidak di-commit karena bisa dibangun ulang), menjalankan semua file di `sql/`, lalu semua tes di `tests/`. Hasil yang diharapkan di akhir: `9 tes: 9 lulus, 0 gagal`. Jika ada tes gagal, program keluar dengan kode 1.

Untuk menjalankan salah satu kueri analisis setelah build:

```bash
python -c "import duckdb; print(duckdb.connect('warehouse.duckdb', read_only=True).sql(open('analysis/01_top_volatile_currencies.sql').read()))"
```

## Kualitas data

Tiap tes adalah satu kueri yang mencari baris bermasalah; hasil 0 baris berarti lulus. Yang diperiksa: kelengkapan hari kerja (tiap hari kerja TARGET punya kurs), keunikan baris fakta, integritas referensi (tanggal dan mata uang ada di dimensi), nilai kurs yang sehat, serta konsistensi jumlah baris dan nilai di kedua mart.

Tiap tes dibuktikan bisa gagal dengan merusak data secara sengaja (uji mutasi dan dilakukan manual), lalu dikembalikan. GitHub Actions menjalankan `build.py` pada setiap push dan pull request.

## Hasil analisis

Periode data: 31 Desember 2025 sampai 11 Desember 2026.

- **Rupiah:** kurs IDR per USD naik dari 16.716 menjadi 18.391 (sekitar +10%; rupiah melemah terhadap dolar). Rupiah menempati peringkat 6 pada perubahan kumulatif (nilai mutlak, peringkat 1 adalah TRY), tetapi peringkat 24 pada volatilitas harian (simpangan baku perubahan harian, peringkat 1 adalah BRL). Artinya rupiah bergerak jauh ke satu arah dengan goyangan harian yang kecil.
- **Kurs silang ke rupiah (11 Desember 2026):** 1 GBP ≈ Rp23.830, 1 CHF ≈ Rp21.404, 1 EUR ≈ Rp19.899, 1 USD = Rp18.391. Nilai per unit yang kecil (1 JPY ≈ Rp114, 1 KRW ≈ Rp13,9) bukan berarti mata uangnya lemah, melainkan satuannya kecil.
- **BGN** hanya ada pada 31 Desember 2025, karena Bulgaria memakai euro sejak 1 Januari 2026 dan ECB menghapus lev dari kurs referensinya.
- **Kelengkapan:** 248 hari kerja dikurangi 4 hari penutupan TARGET (1 Jan, 3 Apr, 6 Apr, 1 Mei 2026) sama dengan 244, jumlah tanggal di data.

## Keputusan desain

### 1. DuckDB, bukan PostgreSQL

**Keputusan:** Menggunakan DuckDB sebagai mesin Data Warehouse.

**Alasan:** Merupakan database analitik yang berjalan langsung di dalam memori aplikasi (seperti Python atau R) tanpa perlu server terpisah, bukan transaksi. DuckDB menyimpan data per kolom dan memprosesnya dalam batch, sedangkan Postgres menyimpan per baris dan lebih cocok untuk aplikasi transaksional (OLTP). DuckDB cukup `pip install` tanpa server dan bisa membaca CSV langsung lewat SQL, sehingga project mudah dijalankan siapa pun.

**Trade-Off:** Postgres jauh lebih umum di dunia kerja, dan DuckDB tidak dirancang untuk banyak pengguna yang mengeksekusi query ke file database yang sama pada waktu bersamaan.

### 2. View untuk staging dan mart, tabel untuk raw, dimensi, dan fakta

**Keputusan:** `stg_kurs` dan kedua mart berupa VIEW; tabel raw, dimensi, dan fakta berupa TABLE.

**Alasan:** View hanya menyimpan kueri, selalu mengikuti sumbernya, dan cocok untuk perubahan ringan serta data sekecil ini. Tabel menyimpan hasil, sehingga stabil dan cepat dibaca, cocok untuk hasil yang dipakai banyak kueri.

**Trade-Off:** View dihitung ulang setiap dibaca, jika data jutaan baris atau dipakai dashboard, mart dipindah menjadi tabel. Tabel baru sempurna setelah `build.py` dijalankan lagi.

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