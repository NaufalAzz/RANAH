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
`[{"adm4":"13.71.09.1001","desa":"...","kecamatan":"...","kotkab":"...","provinsi":"Sumatera Barat","terverifikasi":true,"sumber_kode":"https://www.bmkg.go.id/cuaca/prakiraan-cuaca/13.71.09.1001"}]`.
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

### Build release Android

Salin `android/key.properties.example` menjadi `android/key.properties`, lalu isi path
keystore dan kata sandinya. File itu diabaikan Git; jangan pernah di-commit.

```powershell
cd ranah_mobile
flutter build appbundle --release --dart-define=RANAH_API_BASE_URL=https://domain-anda/api
```

Tanpa `key.properties`, artefak release tidak ditandatangani. Gunakan launcher debug untuk
pengujian lokal dan keystore rilis untuk distribusi. Application ID ada di
`android/app/build.gradle.kts`; tetapkan sebelum unggahan pertama karena tidak dapat diubah
setelah dirilis.

Build Web QA memakai `http://127.0.0.1:18000/api` sebagai default. Untuk build staging:

```powershell
$env:RANAH_API_BASE_URL = 'https://domain-anda/api'
.\scripts\qa.ps1 build
```

## 4. Staging dan produksi

### Berita kurasi

`CuratedDisasterNewsSeeder` tidak berjalan otomatis di VPS. Setelah migrasi dan backup DB, tinjau isi serta lisensi gambar, lalu impor eksplisit dengan `php artisan db:seed --class=CuratedDisasterNewsSeeder --force`. Seeder memakai `sumber_id` agar dapat dijalankan ulang tanpa menggandakan artikel; verifikasi jumlah dan edisi melalui `/api/berita?edisi=semua&per_page=50`. Jangan menjalankan seluruh `db:seed --force` tanpa meninjau seeder lain.

1. Sajikan Laravel dari `ranah-api/public` lewat HTTPS. Set `APP_ENV=production`, `APP_DEBUG=false`, `APP_URL` ke origin API HTTPS, dan `RANAH_CORS_ALLOWED_ORIGINS` ke daftar origin Web HTTPS persis, tanpa path atau slash akhir. Jalankan `php artisan migrate --force` dan `php artisan config:cache` setelah konfigurasi terpasang. Jangan gunakan akun demo dari `--seed`.
2. Build Web dan Android dengan `RANAH_API_BASE_URL=https://<host-api>/api`. Sajikan `build/web` di root origin Web. Host perlu mengembalikan `index.html` untuk rute Flutter seperti `/peta` dan `/berita/<id>`; request aset yang hilang dan request API tetap harus menghasilkan respons yang sesuai. Uji buka tautan langsung, refresh, dan Back browser.
3. Pasang `php artisan schedule:run` setiap menit dari direktori Laravel, contohnya `* * * * * cd /srv/ranah-api && /usr/bin/php artisan schedule:run`. Jalankan satu scheduler dan pakai cache persisten yang sama dengan API. Pantau `/up` untuk liveness dan `php artisan ranah:status-sumber` untuk data: exit nonnol berarti setidaknya satu sumber gagal, kosong konfigurasinya, kedaluwarsa, atau terlalu lama. Gempa dan peringatan dini diberi ambang 20 menit, sinkronisasi prakiraan 18 jam ditambah cek per ADM4, dan daftar MAGMA 10 jam. Polling MAGMA setiap delapan jam memberi ruang bagi cooldown enam jam setelah unduhan selesai. Status MAGMA memeriksa pengambilan daftar terakhir, bukan umur setiap laporan gunung.
4. Pertahankan DB, `storage/app/private` (lampiran pengaduan), dan `storage/app/public` (media publik) antar deploy. Simpan versi artefak, cadangkan DB serta lampiran, dan uji pemulihan bersama sebelum rilis. Rollback artefak harus kompatibel dengan migrasi yang sudah diterapkan; jangan memulihkan snapshot dengan menimpa pengaduan yang masuk sesudahnya. Set batas unggah PHP per file minimal `5M`, `post_max_size` dan batas body reverse proxy minimal `20M`, lalu uji tiga lampiran berukuran maksimum.

### Pengaduan RANAH

Di luar `local` dan `testing`, Laravel menolak pengaduan secara bawaan. Build Flutter rilis juga menyembunyikan formulir secara bawaan; kontak darurat tetap tersedia. Setelah tim siap, set `RANAH_COMPLAINTS_ENABLED=true` di backend, perbarui cache konfigurasi, dan build Flutter dengan `--dart-define=RANAH_COMPLAINTS_ENABLED=true`. Untuk build lewat `scripts/qa.ps1`, set `$env:RANAH_COMPLAINTS_ENABLED = 'true'`; build QA yang memakai URL lokal bawaan tetap menampilkan formulir untuk pengujian.

Isi `RANAH_COMPLAINT_EMAIL` dengan inbox tim dan SMTP yang berfungsi di host rilis. Gunakan SMTP untuk produksi; log mailer dapat menulis isi laporan ke log. Email memberi nomor laporan dan ringkasan. Pelapor tidak perlu login; alamat yang diisi menjadi `Reply-To`, tidak terverifikasi, dan tidak dikirimi balasan otomatis. Lampiran hanya tersedia lewat akses operator yang berwenang ke penyimpanan privat. Tentukan penanggung jawab inbox, cara menindaklanjuti per nomor laporan, dan masa simpan laporan, email, serta cadangan. Halaman `/admin` masih prototipe.

Batas kirim memakai cache Laravel bersama: 5 percobaan/menit/IP, 20/jam/IP, dan 3/jam untuk pasangan email+IP. Jika memakai reverse proxy, teruskan IP klien dari proxy yang dipercaya saja. Pantau volume laporan, respons 429, dan kapasitas SMTP; bot dari banyak IP tetap bisa melewati kuota per alamat jaringan.

Sebelum mengaktifkan formulir publik, aktifkan sementara di staging untuk mengirim laporan uji dari Web dan Android rilis. Pastikan nomor referensi tampil, tombol Balas pada inbox menunjuk ke email uji, request dengan kunci sama tidak mengirim ulang email, dan lampiran tetap privat. Cek 429 dengan data uji dan pastikan isian tidak hilang. Uji juga mode nonaktif: formulir tersembunyi, API mengembalikan 503, dan kontak darurat tetap tersedia. Jika SMTP gagal, laporan masih tersimpan; operator perlu memantau log berdasarkan nomor laporan karena sistem belum mengirim ulang email otomatis.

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
