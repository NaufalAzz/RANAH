# Menjalankan dan mendemonstrasikan QA

Regresi STT Android: dari `packages/ranah_accessibility` jalankan `flutter test --no-pub test/device_voice_engine_test.dart`. Jalankan suite Flutter lengkap melalui `scripts/qa.ps1 -Category flutter` dari root. Jangan menjalankan Gradle bersamaan dengan pengujian/build Flutter pada laptop ini. Build, pemasangan tanpa hapus data, log aman dan urutan ucapan pengguna: [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md).

Privasi kontak: jalankan `flutter test --no-pub test/contact_privacy_test.dart` dari `packages/ranah_accessibility`, lalu `npx playwright test tests/e2e/contact-privacy.spec.js` dari root setelah build web QA. Seluruh regresi tetap melalui `scripts/qa.ps1 -Category all`. Tes memakai penyimpanan fixture, profil browser terisolasi dan mock telepon; jangan arahkan tes ke data kontak produksi. Panduan keamanan dan pemeriksaan fisik: [CONTACT_PRIVACY](../voice/CONTACT_PRIVACY.md).

Gunakan PHP 8.3, Composer, Flutter 3.47.2, Node 22+, dan PowerShell (Windows) atau pwsh (Linux/macOS). Jalankan `composer install` dalam `ranah-api`, lalu `npm ci` dan `npx playwright install chromium` dari root. Pada Linux runner gunakan `npx playwright install --with-deps chromium`.

## Seluruh pemeriksaan

```powershell
# Windows, dari root repository
npm test

# PowerShell 7, termasuk Ubuntu GitHub Actions
pwsh -File scripts/qa.ps1
```

Urutan: PHPUnit, pub get/analyze/test paket bersama, web, mobile, build release JavaScript, Playwright desktop dan Pixel 7, lalu laporan Markdown. Jangan menjalankan beberapa proses Flutter bersamaan pada laptop ini. Skrip berhenti pada kegagalan dan tetap mencoba membuat laporan; kategori sesudah kegagalan mungkin masih memakai artifact sebelumnya. Baca waktu artifact sebelum menyimpulkan seluruh putaran selesai.

## API dan Flutter terpisah

```powershell
npm run test:api
npm run test:flutter

cd ranah-api
php artisan test --compact
php artisan test --testsuite=Feature --filter=Pengaduan
cd ..

cd packages/ranah_accessibility
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --concurrency=1
cd ../..

cd ranah_web
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --concurrency=1
flutter test --no-pub test/map_page_test.dart
cd ..

cd ranah_mobile
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --concurrency=1
flutter test --no-pub test/mobile_map_integration_test.dart
cd ..
```

API memakai SQLite `:memory:` dan tidak memerlukan database aplikasi. Pengujian Flutter di atas adalah unit/widget/integrasi dengan dependency fake; tidak menjalankan APK pada Android fisik. Untuk validasi perangkat, gunakan [checklist Android](ANDROID_MANUAL_CHECKLIST.md).

## Demonstrasi Playwright kepada dosen

```powershell
npm run build:qa
npm run test:e2e                 # headless, seluruh skenario
npm run test:e2e:ui              # UI Mode interaktif
npm run test:e2e:headed          # browser terlihat
npm run test:e2e:debug           # Inspector, proyek desktop
npm run test:e2e:report          # HTML report hasil eksekusi terakhir

# Contoh demo terfokus, satu browser
npm run test:e2e:headed -- --project=desktop --grep QA-E10
npm run test:e2e:ui -- --project=desktop
npm run qa:report
```

UI Mode menyediakan daftar kasus, tombol run dan snapshot langkah. Pilih kasus dan tekan Run; headed mode menjalankan assertion yang sama sambil menampilkan browser. Jangan menjalankan mode bersamaan: port 18000/18080 dipakai server QA. Hentikan dengan Ctrl+C sebelum berpindah mode. Jangan mengubah assertion saat demonstrasi.

Perintah `test:e2e:ui` memakai `--trace=on`, `--reporter=line`, dan `--output=qa-results/ui/test-results`. Trace tes yang lulus tetap tersedia untuk timeline Before/After. Demo UI tidak menimpa JSON/HTML suite penuh atau folder `test-results/` dari eksekusi utama. Pemakaian `npx playwright test --ui` langsung tanpa opsi tersebut dapat menulis ulang reporter dari konfigurasi utama.

Urutan demo singkat: pilih proyek desktop, ketik `QA-E10` pada Filter, klik Run all atau F5, tunggu `1/1 passed`, lalu pilih kasus yang lulus. Buka panel Actions dan pilih langkah untuk melihat snapshot Before/After. Kasus ini menyimulasikan tile gagal dan API peta 503; hasilnya membuktikan penanganan kegagalan, bukan ketersediaan penyedia peta langsung. Sesudah Ctrl+C, buka `npm run test:e2e:report`, periksa `Passed20`/`Failed0`, lalu pilih QA-E10 untuk menampilkan Test Steps.

Playwright menyalakan Laravel dan static server sendiri, memakai database/storage baru dalam `qa-results/api-*`; API aplikasi Laragon tidak dipakai. Build QA mengarah ke `127.0.0.1:18000/api`. Build ini untuk demo pada laptop, bukan untuk dibuka lewat IP laptop dari HP.

HTML ada di `playwright-report/index.html`; JSON di `qa-results/e2e.json`. Screenshot dan trace disimpan pada kegagalan di `test-results/`. Buka trace dengan `npx playwright show-trace <path-ke-trace.zip>`. `TEST_RESULTS.md` merangkum artifact per runner; HTML berisi hasil browser, bukan seluruh PHPUnit/Flutter.

Verifikasi tambahan melalui browser otomatis berhasil menjalankan filter dan tombol Run UI Mode: QA-E10 desktop lulus 1/1 dan panel Actions menampilkan langkah serta snapshot. SHA256 JSON dan HTML suite penuh sama sebelum/sesudah demo. HTML report juga dibuka di Chromium: ringkasan Passed20/Failed0, detail QA-E10 dan Test Steps berhasil ditampilkan. Bukti ada di `qa-results/ui-smoke.txt`, `ui-demo-snapshot.txt`, `ui-demo.png`, `html-smoke.txt`, `html-demo-snapshot.txt`, dan `html-demo.png`. Ini pengujian browser otomatis, bukan klaim pemeriksaan manual oleh manusia.

Headed mode benar-benar menjalankan QA-E02 pada emulasi Pixel 7 dan lulus, dengan assertion yang sama. Putaran awal menemukan klik input di luar viewport mengenai dropdown setelah pesan validasi menambah tinggi form. Helper kini menggulir canvas Flutter, memeriksa fokus, dan memeriksa nilai sebelum pindah field; tidak menambah retry runner atau mengurangi assertion. Bukti awal disimpan di `qa-results/full-run-before-focus-fix.txt` dan `qa-results/e2e-before-focus-fix/`; bukti headed di `qa-results/headed-run.txt`. Hasil seluruh rangkaian pada sesi finalisasi sebelumnya ada di `qa-results/full-run.txt`: 417 PASS, 0 FAIL dan 10 SKIP dari 427 kasus, termasuk 20/20 E2E. Demo tambahan tidak dihitung lagi dalam total dan tidak berarti seluruh suite dijalankan ulang pada sesi demo.

Dokumentasi resmi: [UI Mode](https://playwright.dev/docs/test-ui-mode), [webServer](https://playwright.dev/docs/test-webserver), dan [reporter HTML](https://playwright.dev/docs/test-reporters#html-reporter).

## GitHub Actions

`.github/workflows/qa.yml` memiliki trigger push dan pull_request, permission contents:read, satu job Ubuntu, instalasi PHP/SQLite/GD, Node, Flutter, Composer/npm/Chromium, serta `pwsh ./scripts/qa.ps1`. APP_KEY dibuat sementara. Artifact diunggah dengan `if: always()` termasuk jika pengujian gagal: hasil XML/JSON/JSONL, TEST_RESULTS.md yang dihasilkan runner, HTML, serta trace/screenshot kegagalan.

Validasi statis workflow lokal berbeda dari eksekusi hosted runner. Setelah push/PR, buka tab Actions → RANAH QA, periksa seluruh step, unduh artifact `qa-results`, lalu catat URL run, commit SHA, waktu, dan hasil. Eksekusi GitHub belum diuji pada sesi ini; jangan menyebut CI PASS sebelum ada run tersebut.

## Suara dan kontak

Dari packages/ranah_accessibility jalankan `flutter test --no-pub test/voice_intent_test.dart test/contact_repository_test.dart test/phone_number_test.dart test/voice_contact_flow_test.dart test/contact_management_test.dart`. Jalankan `flutter analyze --no-pub` dan suite penuh dari masing-masing direktori paket/aplikasi, bukan root monorepo yang berisi artefak Dart di qa-results.

Dari root, `npx playwright test tests/e2e/voice-contacts.spec.js` memakai build web QA terbaru. `npm run test:e2e:ui`, `npm run test:e2e:headed`, dan `npm run test:e2e:report` tetap tersedia. Mock layanan suara serta intersepsi tel wajib dipertahankan untuk demo otomatis; jangan menggantinya dengan panggilan darurat nyata. Hasil dan batas benchmark ada di [VOICE_TEST_RESULTS.md](VOICE_TEST_RESULTS.md).

Kompilasi Kotlin saja dapat diperiksa dari ranah_mobile/android dengan `.\gradlew.bat :app:compileDebugKotlin --offline --init-script ..\..\scripts\gradle-memory-audit.init.gradle --info` memakai JDK Android Studio yang sesuai. Batas heap/metaspace/code cache/CPU, satu worker dan Kotlin in-process dibaca dari `gradle.properties`; jangan menimpa seluruh JVM args dengan contoh CLI lama. [ANDROID_MEMORY](ANDROID_MEMORY.md) memuat konfigurasi efektif, hasil dua tahap build dan cara menjalankan pada HP. Pemeriksaan ini tidak membangun/menguji iOS dan tidak membuktikan dialer HP bekerja. Setelah perubahan Kotlin/Swift, hentikan lalu jalankan ulang aplikasi; hot reload tidak memperbarui kode native.

## Pengujian direct call

```powershell
cd C:\laragon\www\RANAH\packages\ranah_accessibility
flutter test --no-pub test/direct_voice_call_test.dart test/voice_contact_flow_test.dart

cd C:\laragon\www\RANAH
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/qa.ps1 -Category all
```

Seluruh telepon pada tes tersebut dimock; tidak menjalankan ACTION_CALL perangkat. Tes mencakup preferensi/izin/capability melalui mock MethodChannel, keyboard/toggle, batas target, konfirmasi dan hasil native aman/tidak pasti. Tidak mengubah mock menjadi panggilan darurat untuk demonstrasi. Panduan menjalankan APK debug lewat USB atau IP laptop, izin Android dan pengukuran latensi: [DEVICE_TESTING](../voice/DEVICE_TESTING.md).

Toggle berada pada Menu → Pengaturan Suara dan Privasi, default nonaktif. Android compile membutuhkan JDK, Android SDK dan cache Gradle yang sesuai. Peringatan deprecated isVoiceCapable/isEmergencyNumber pada cabang Android lama merupakan jalur kompatibilitas; cabang Android baru memakai API pengganti. UI Mode/headed/HTML report tetap memakai perintah di atas dan tidak menguji izin Telepon Android.
