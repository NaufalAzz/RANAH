# RANAH — Aplikasi Siaga Bencana

Platform informasi kebencanaan Sumatera Barat: peta rawan bencana, aktivitas gunung api
(PVMBG level I–IV), panduan mitigasi, kontak darurat, prakiraan cuaca BMKG, dan berita
kebencanaan. Terdiri dari backend Laravel, aplikasi web, aplikasi Android, dan satu paket
widget bersama.

## Struktur

| Folder | Isi |
| --- | --- |
| `ranah-api/` | Backend Laravel 13 (REST API, sinkronisasi BMKG/MAGMA, impor arsip BNPB) |
| `ranah_web/` | Aplikasi Flutter Web |
| `ranah_mobile/` | Aplikasi Flutter Android |
| `packages/ranah_accessibility/` | Widget, token tema, dan mesin animasi bersama web + mobile |
| `docs/` | Panduan setup, QA, suara, dan audit |

## Mulai cepat

```powershell
cd ranah-api ; composer install ; Copy-Item .env.example .env ; php artisan key:generate
php artisan migrate --seed ; php artisan serve --host=0.0.0.0 --port=8000

cd ../ranah_web ; flutter pub get
flutter run -d chrome --dart-define=RANAH_API_BASE_URL=http://127.0.0.1:8000/api
```

Langkah lengkap (backend, Android, isi data cuaca/gunung, troubleshooting):
**[docs/SETUP.md](docs/SETUP.md)**.

## Data

Semua data ditampilkan apa adanya dari sumber resmi: BMKG (prakiraan cuaca 3 hari,
gempa, peringatan dini) dan PVMBG/MAGMA Indonesia (level dan laporan gunung api).
Tidak ada angka, hari prakiraan, atau metrik cuaca yang dikarang di aplikasi.

## Lisensi aset

Foto, font, dan batas wilayah memakai lisensi masing-masing; lihat berkas
`*.LICENSE.txt` di `packages/ranah_accessibility/assets/`.
