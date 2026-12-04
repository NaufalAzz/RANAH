# Rencana QA RANAH

Pembaruan 4 Desember 2026, privasi kontak: audit penyimpanan/log/API, migrasi native, kunci opsional, penghapusan lokal dengan konfirmasi, pembatasan suara/telepon saat terkunci, serta Menu yang tetap dapat diakses. Tambahan 22 tes shared dan empat kasus Chromium memakai fixture/container terisolasi dan mock telepon. Jalankan kembali API, tiga analyzer/suite Flutter, release JavaScript, regresi browser dan kompilasi Kotlin. Hasil aktual ada pada [VOICE_TEST_RESULTS](VOICE_TEST_RESULTS.md); threat model, daftar file dan checklist autentikasi/backup/perangkat ada pada [CONTACT_PRIVACY](../voice/CONTACT_PRIVACY.md). Tidak memakai data kontak produksi, melakukan panggilan nyata, atau menganggap build/mocks sebagai verifikasi perangkat fisik.

Tanggal pekerjaan: 30 November 2026. Cakupan: pengembangan pada proyek yang ada, tanpa redesign atau penggantian stack.

## Hasil analisis proyek

| Bagian | Stack dan tanggung jawab |
| --- | --- |
| `ranah-api` | Laravel 13.38.0, PHP 8.3, Sanctum 4.3.3, PHPUnit 12.5.40. API publik dan sinkronisasi data sumber. |
| `ranah_web` | Flutter 3.47.2 / Dart 3.13.2. Website responsif dengan navigasi internal melalui `RanahShell`. |
| `ranah_mobile` | Flutter, geolocator, image_picker, SQLite untuk cache offline, shared_preferences dan url_launcher. |
| `packages/ranah_accessibility` | Komponen bersama: suara, materi mitigasi, kontak, referensi gunung/KRB, tooltip dan validator. |
| `tests/e2e` | Playwright 1.58.2, Chromium desktop 1280×900 dan emulasi Pixel 7. |

## Inventaris fitur dan alur

| Fitur | Halaman / layanan | Input, perubahan data dan batas proses |
| --- | --- | --- |
| Beranda dan intro | welcome/intro, home, main shell | Intro dapat dilewati; beranda memuat berita dan notifikasi. |
| Gunung dan laporan | volcanic_activity, volcano/gunung_report, GunungController | Pencarian, filter, detail gunung aktif dan laporan terkait; data dibaca dari API. |
| Peta dan KRB | map, volcano_interactive_map, hazard analysis | Izin lokasi, validasi koordinat, analisis spasial BIG/InaRISK, penanda sumber dan status ketersediaan data. |
| Titik kumpul dan rute | OSM repository, evacuation_route, RouteSimulationController | Tujuan harus ada pada dataset; geometri area tanpa akses terverifikasi ditolak; routing gagal tidak menghasilkan klaim rute berhasil. |
| Berita dan detail | news/news_detail, BeritaController | Pencarian, kategori, wilayah, tanggal; hanya konten terbit dan waktu yang layak tampil. Gambar lokal dibatasi tipe dan path. |
| Notifikasi dan cuaca | notifications, NotifikasiController, BmkgForecastController | Feed BMKG relevan Sumatera Barat, masa berlaku, pagination, ADM4 terkonfigurasi, data lama/kosong. MAGMA tidak digabungkan ke feed BMKG. |
| Mitigasi dan panduan Siaga | mitigation pages dan paket bersama | Navigasi tahap belajar dan panduan; bukan mutasi data server. |
| Kontak darurat | emergency_contacts/contact_complaint | Nomor terverifikasi, sumber, konfirmasi sebelum membuka aplikasi telepon; nomor belum terverifikasi tidak langsung ditelepon. |
| Pengaduan | formulir web/mobile dan POST /api/pengaduan | Isian dan persetujuan → validasi → unggah privat → transaksi DB → kuitansi penerimaan. Gagal mempertahankan isian; retry memakai kunci yang sama. |
| Suara dan ukuran teks | voice_navigation_sheet, kontrol ukuran teks web | Perintah suara mengarah ke tujuan yang tersedia; keadaan izin/layanan ditangani. |
| Admin | admin_login/admin_panel | Pratinjau yang sudah diberi keterangan; tidak ada endpoint login/logout atau CRUD admin. Tidak menganggap pratinjau sebagai autentikasi. |
| Cache offline mobile | gunung/news/notification stores | Cache, fallback data tersimpan dan informasi kesegaran diuji pada tes Flutter yang tersedia. |

Database memiliki tabel pengguna/token, gunung/laporan, berita, kategori/langkah mitigasi, kontak darurat, gempa, notifikasi/log, titik/rute evakuasi, zona bencana, pengaduan, serta tabel framework. Relasi dan constraint mengikuti migration yang sudah ada. Tidak menambahkan alur status, hak akses atau larangan hapus yang belum ada kebutuhan dan endpoint-nya.

## Strategi pengujian

- **Unit:** validator bersama, kunci retry, filter berita, referensi gunung, panduan Siaga, parser MAGMA dan transformasi data.
- **Integrasi:** API/SQLite, hubungan gunung-laporan, autentikasi `/api/user`, CORS, feed sumber, routing/spasial dengan fake HTTP, upload privat, rollback dan idempotensi pengaduan. Tes repository Flutter memakai MockClient untuk kontrak HTTP.
- **Widget/regresi:** seluruh suite lama web, mobile dan paket bersama, termasuk navigasi, pencarian, filter, keadaan kosong/gagal, peta, mitigasi, suara, formulir dan ukuran layar.
- **E2E:** build Flutter sebenarnya, interaksi melalui semantics aksesibilitas, pengaduan ke Laravel sebenarnya, serta kegagalan yang disimulasikan secara eksplisit melalui route Playwright.
- **Pemeriksaan statis/build:** `flutter analyze`, `dart format`, Laravel Pint dan build web release.

## Isolasi dan prasyarat

PHPUnit memaksa `DB_CONNECTION=sqlite`, `DB_DATABASE=:memory:`, cache array dan `APP_ENV=testing`. `RefreshDatabase` hanya berlaku pada database pengujian itu. Jangan menjalankan suite menggunakan configuration cache produksi; hapus cache konfigurasi lokal bila sebelumnya dibuat.

Playwright meluncurkan `scripts/qa-api-server.mjs`: membuat database baru dan storage baru dalam `qa-results/api-*`, lalu menjalankan migration pada database itu. Tidak memakai data aplikasi. Server web QA menggunakan port 18080 dan API port 18000. Server yang sudah memakai port tersebut tidak akan dipakai ulang.

Prasyarat: PHP 8.3 dengan SQLite, GD, fileinfo dan mbstring; Composer; Flutter 3.47.2; Node 22+; PowerShell/pwsh; Chromium Playwright. Instalasi:

```powershell
cd ranah-api
composer install
cd ..
npm ci
npx playwright install chromium
```

## Perintah eksekusi

```powershell
npm test                  # API, ketiga suite Flutter, analyze, build, E2E, laporan
npm run test:api          # PHPUnit Unit + Feature
npm run test:flutter      # paket bersama, web, mobile + analyze
npm run build:qa          # build web untuk endpoint QA
npm run test:e2e          # memerlukan build QA terbaru
npm run test:e2e:ui       # UI Mode
npm run test:e2e:headed   # browser terlihat
npm run test:e2e:report   # HTML hasil browser terakhir
npm run qa:report         # laporan berdasarkan artifact yang sudah ada

./scripts/qa.ps1 -Category unit
./scripts/qa.ps1 -Category integration
```

Kategori unit/integration memilih suite PHPUnit terkait; keduanya menjalankan regresi Flutter lengkap karena proyek mengelompokkan unit dan widget per fitur. Untuk fokus satu fitur gunakan `php artisan test --filter=Pengaduan` atau `flutter test test/complaint_api_test.dart` dari direktori proyek yang sesuai.

## Kriteria dan bukti

Hasil tidak dihitung dari jumlah file. Assertion runner menjadi dasar PASS/FAIL per test. JSON Flutter, JUnit PHPUnit dan laporan JSON/HTML Playwright tersimpan di `qa-results/` dan `playwright-report/`; `TEST_RESULTS.md` dihasilkan oleh `scripts/qa-report.mjs`. Laporan memisahkan test selesai, gagal, dilewati dan belum selesai.

Workflow `.github/workflows/qa.yml` menjalankan pemeriksaan pada push/PR. Kredensial layanan tidak disimpan; key enkripsi khusus pengujian dibuat saat job berjalan. Hasil CI sendiri harus diperiksa setelah workflow dijalankan di GitHub.

## Perbaikan yang ditemukan

1. Menyamakan aturan telepon, batas panjang dan deskripsi yang sebelumnya berbeda antara web, mobile, API.
2. Menambahkan pasangan koordinat pada pengaduan dan pesan validasi Indonesia.
3. Menampilkan error server di dekat kolom, menjaga isian dan mengunci kontrol selama kirim.
4. Mencegah duplikasi retry dengan kunci unik DB dan hash payload, tanpa mengubah kompatibilitas klien lama yang belum mengirim kunci.
5. Menangani pembacaan foto mobile dari byte, batas lampiran dan timeout saat membaca respons.
6. Menghindari pesan exception server mentah pada respons API 5xx.
7. Menghapus ketergantungan tes gambar pada file storage aplikasi yang tidak ikut repository.
8. Menyesuaikan dua tes MAGMA lama dengan pemisahan feed BMKG yang memang diterapkan pada source dan tes notifikasi lain.
9. Menambahkan Overlay untuk tooltip kontrol ukuran teks yang terletak di builder MaterialApp.
10. Memisahkan batas semantics kontrol ukuran teks dan melengkapi nama tombol ikon agar navigasi tidak terbaca dua kali.
11. Memperjelas warna label/ikon bantuan pada field gelap serta mencegah spinner mengubah peran aksesibilitas tombol kirim.
12. Mengaktifkan 15 tes peta lama, memberi alasan eksplisit pada 10 kasus UI legacy, dan menambah tes kegagalan/timeout/pemulihan Siaga serta kegagalan tile browser.
13. Memulihkan timeout 40 detik pada analisis Siaga web/mobile dan membungkus teks legenda yang sebelumnya overflow pada ukuran teks 170%.
14. Menyediakan aset font Cupertino melalui paket bersama; peringatan Wasm/TTS tetap dicatat tanpa disembunyikan.
15. Memperbaiki helper E2E untuk menggulir canvas Flutter sebelum klik input, lalu memeriksa fokus/nilai. Ini menindaklanjuti kegagalan nyata pada QA-E02 mobile setelah error validasi mengubah tinggi form; assertion dan batas timeout tidak dikurangi.
16. Memisahkan output demo UI Mode dari laporan utama dan mengaktifkan trace tes lulus. Filter/Run/trace UI serta navigasi detail HTML diverifikasi melalui browser otomatis; hash laporan utama dipastikan tetap sama.

## Batas cakupan

Suite awal memiliki 24 tes peta web dan 1 mobile yang dilewati tanpa alasan. Setelah audit, 15 diaktifkan kembali; 9 web dan 1 mobile tetap SKIP karena memerlukan UI legacy yang tidak dipasang. Seluruh kasus/assertion legacy dipertahankan. Rincian satu per satu ada di [MAP_SKIP_AUDIT.md](MAP_SKIP_AUDIT.md). Tes tambahan memeriksa alur Siaga yang benar-benar aktif dan kegagalan tile/layanan pada browser; kontrak routing tetap diuji API/repository.

[RUNNING_TESTS.md](RUNNING_TESTS.md) memuat perintah API/web/Flutter dan demonstrasi UI/headed/HTML. [ANDROID_MANUAL_CHECKLIST.md](ANDROID_MANUAL_CHECKLIST.md) memuat checklist fisik yang belum dijalankan. [BUILD_WARNINGS.md](BUILD_WARNINGS.md) memisahkan perbaikan font dari keterbatasan Wasm/TTS. Workflow push/PR lulus actionlint 1.7.7 secara lokal (shellcheck/pyflakes tidak tersedia dan dinonaktifkan); bukti `qa-results/workflow-lint.txt`. Ini belum merupakan hasil CI hosted runner.

HP fisik, browser selain Chromium, izin GPS/telepon/galeri asli, speech engine asli, koneksi live sumber eksternal, deployment, beban paralel banyak pengguna dan eksekusi GitHub Actions memerlukan verifikasi lingkungan masing-masing. Pengujian tidak mengklaim layanan bencana selalu tersedia atau rute merupakan jalur evakuasi terverifikasi.

## Suara dan kontak (4 Desember 2026)

Cakupan tambahan: intent bertipe, navigasi lama/back, koreksi/negasi, CRUD dan alias kontak lokal, kategori nasional+daerah+pribadi, favorit, pemilih kontak opt-in, nomor pendek/panjang/+62, serta konfirmasi target 30 detik. Semua telepon dimock. Lihat [hasil dan batas bukti](VOICE_TEST_RESULTS.md) dan [kontrak implementasi](../voice/README.md). Browser menguji Web Speech palsu; ini bukan benchmark akurasi STT.
