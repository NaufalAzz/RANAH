# Menjalankan RANAH di perangkat lain

Panduan singkat untuk membangun dan menjalankan proyek dari nol.

## Prasyarat

| Kebutuhan | Versi |
| --- | --- |
| PHP + Composer | PHP 8.3+, Composer 2 |
| Flutter | 3.35 atau lebih baru (repo ini dibuat dengan 3.47.2 / Dart 3.13.2) |
| Database | MySQL 8 **atau** SQLite |
| Node.js | opsional, hanya untuk tes Playwright di `tests/e2e` |

## 1. Backend (Laravel)

```powershell
cd ranah-api
composer install
Copy-Item .env.example .env
php artisan key:generate
```

Atur database di `.env`. Paling mudah SQLite:

```
DB_CONNECTION=sqlite
```

Lalu:

```powershell
php artisan migrate --seed
php artisan serve --host=0.0.0.0 --port=8000
```

`--seed` membuat satu akun demo: `test@example.com` (password default factory, lihat
`database/factories/UserFactory.php`).

Isi `BMKG_WEATHER_ADM4_AREAS` di `.env` sebelum menjalankan sinkronisasi cuaca. Formatnya
`[{"adm4":"13.71.09.1001","desa":"...","kecamatan":"...","kotkab":"...","provinsi":"Sumatera Barat","sumber_kode":"https://www.bmkg.go.id/cuaca/prakiraan-cuaca/<adm4>"}]`.
Hanya isi area yang kode ADM4 dan namanya benar-benar terverifikasi di halaman BMKG — jangan
mengarang lokasi.

Isi data gunung api dan jadwalkan polling:

```powershell
php artisan ranah:sync-magma --semua-laporan
php artisan schedule:work   # cuaca, gempa, peringatan dini; biarkan berjalan
```

Tanpa `schedule:work`, endpoint cuaca/gempa mengembalikan data lama atau kosong.

## 2. Web (Flutter)

Di Windows, setelah setup backend selesai dan Chrome terpasang, jalankan dari root repo:

```powershell
.\ranah-web.ps1
```

Skrip menyalakan backend jika belum berjalan, lalu membuka Flutter Web di Chrome.
Backend tetap berjalan setelah Flutter berhenti; hentikan dengan `.\ranah.ps1 stop`.

Untuk menjalankan Web secara manual:

```powershell
cd ranah_web
flutter pub get
flutter run -d chrome --dart-define=RANAH_API_BASE_URL=http://127.0.0.1:8000/api
```

Base URL **wajib** berakhiran `/api` dan berisi skema (`http://` atau `https://`). Kalau memakai
`-d web-server --web-port=5000`, origin `http://localhost:5000` dan `http://127.0.0.1:5000` harus
ada di `RANAH_CORS_ALLOWED_ORIGINS` (`.env` backend).

`--dart-define` bersifat compile-time: hentikan lalu jalankan ulang `flutter run` setelah
mengubahnya. Hot reload tidak cukup.

## 3. Android

Di Windows, setelah setup backend selesai, sambungkan HP dan laptop ke Wi-Fi yang sama.
Colok USB dan izinkan USB debugging. Dari root repo:

```powershell
.\ranah-mobile.ps1
```

Perintah ini menghubungkan ADB lewat Wi-Fi, menyalakan satu backend Laravel untuk web
dan HP, lalu menjalankan Flutter Android saja. Setelah Flutter jalan, kabel USB boleh
dicabut. Backend tetap berjalan setelah Flutter berhenti; hentikan dengan `.\ranah.ps1 stop`.

Untuk menjalankan Android secara manual:

```powershell
cd ranah_mobile
flutter pub get
flutter run -d <device-id> --dart-define=RANAH_API_BASE_URL=http://<IP-LAN-laptop>:8000/api
```

- `adb devices` untuk melihat `<device-id>`.
- HP dan laptop harus satu jaringan; izinkan port 8000 di Windows Firewall.
- USB saja: `adb reverse tcp:8000 tcp:8000`, lalu pakai `http://127.0.0.1:8000/api`.
- Build release wajib HTTPS dan butuh izin mikrofon untuk navigasi suara.
- Detail suara dan perangkat: `docs/voice/DEVICE_TESTING.md`.

## Masalah yang sering muncul

| Gejala | Penyebab |
| --- | --- |
| `Unable to load asset ... hero_mountain_light.jpg` | Manifest aset basi. Hentikan `flutter run`, jalankan ulang penuh (bukan hot reload); untuk web, hapus `build/web` lalu rebuild. |
| Peta/berita/daftar gunung kosong | Backend belum jalan, base URL salah, atau belum `ranah:sync-magma`. |
| Panel cuaca kosong | `BMKG_WEATHER_ADM4_AREAS` kosong atau `schedule:work` tidak berjalan. |
| Error CORS di web | Origin dev belum ada di `RANAH_CORS_ALLOWED_ORIGINS`. |
| Suara tidak membuka halaman | Pastikan layanan pengenalan suara Google aktif dan izin mikrofon diberikan. |

## Tes

```powershell
cd packages/ranah_accessibility ; flutter test
cd ../../ranah_web              ; flutter test
cd ../ranah_mobile              ; flutter test
cd ../ranah-api                 ; php artisan test
```

Panduan QA manual: `docs/qa/ANDROID_MANUAL_CHECKLIST.md`, `docs/qa/TEST_PLAN.md`.
