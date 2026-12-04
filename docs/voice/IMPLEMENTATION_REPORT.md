# Laporan implementasi Suara dan kontak RANAH

## Penyempurnaan privasi kontak

Tahap lanjutan 4 Desember 2026 memakai baseline ACTION_CALL 559 PASS, 0 FAIL, 10 SKIP. Pengaturan lama diperluas menjadi Pengaturan Suara dan Privasi; tidak menambah halaman atau navbar. Penyimpanan, migrasi, penguncian, penghapusan lokal, batas keamanan dan daftar file perubahan dijelaskan pada [CONTACT_PRIVACY](CONTACT_PRIVACY.md). Hasil eksekusi terbaru merujuk [TEST_RESULTS](../qa/TEST_RESULTS.md) dan [VOICE_TEST_RESULTS](../qa/VOICE_TEST_RESULTS.md); angka pada bagian ACTION_CALL di bawah merupakan checkpoint historis.

Tidak mengubah backend, SQL atau dependency; tidak melakukan push, membaca/menghapus kontak produksi, atau melakukan panggilan nyata. Implementasi iOS hanya diperiksa source dan tetap membutuhkan Xcode/perangkat. Android native diperiksa kompilasi; autentikasi dan enkripsi fisik belum diklaim terverifikasi.

## Lanjutan direct voice call dari checkpoint 7fd7978

Tahap ACTION_CALL, 4 Desember 2026. Implementasi dan pengujian lokal; tidak melakukan push atau mengubah workflow GitHub. Backend, database, dependency dan adapter iOS/web tidak diubah. Baseline checkpoint: 521 PASS, 0 FAIL, 10 SKIP.

| Aspek | Pada checkpoint | Implementasi sekarang |
| --- | --- | --- |
| Konfirmasi kontak pribadi | Selalu membuka dialer | Dapat meminta panggilan langsung Android setelah opt-in dan izin |
| Default | ACTION_DIAL | Tetap ACTION_DIAL; direct false pada penyimpanan baru |
| Kontak resmi/daerah/nomor pendek | Dialer | Tetap dialer; Android memeriksa emergency number lagi |
| Izin telepon | Tidak diperlukan | CALL_PHONE hanya untuk direct; diminta ketika toggle diaktifkan |
| Status hasil | Permintaan membuka dialer | Membedakan dialer, diserahkan ke Android, dan status tidak pasti |
| Kegagalan direct | Belum ada | Fallback hanya jika gagal sebelum dispatch; timeout/error tak dikenal tidak mencoba ulang |
| Pengaturan | Tidak ditemukan halaman Pengaturan terpisah | Bagian Pengaturan Suara di halaman Menu/Layanan lama; tidak menambah navbar/rute |

Cara mengaktifkan: Menu → Pengaturan Suara → Panggilan langsung melalui suara → izinkan Telepon. Pengguna dapat menonaktifkan toggle meski perangkat kemudian tidak mendukung panggilan. Android SharedPreferences menyimpan `enabled` dan `asked`; tidak ada upload preferensi/kontak. Web tidak memasang pengaturan Android; Menu iOS menampilkan kontrol nonaktif dengan penjelasan khusus Android.

Target dan mode dibekukan pada prompt 30 detik. ID/nama/nomor/kategori/status bawaan diperiksa kembali saat konfirmasi. Mode dialer tidak bisa dipromosikan ke direct oleh perubahan pengaturan di tengah prompt. Direct memeriksa izin/preferensi/kemampuan kembali di native, menolak duplikasi request ID, dan tidak menyatakan tersambung setelah startActivity. Detail aturan nomor dan kontrak Android: [README](README.md).

Bug yang diperbaiki: hasil cancel/stop audio sebelumnya diabaikan saat konfirmasi; kategori/status bawaan belum dibandingkan saat validasi snapshot; akhir sesi tanpa hasil final masih menyisakan konfirmasi; callback tombol yang berulang dapat menimpa pesan hasil; penulisan ulang nomor resmi dalam format +62/00 kini tetap diblokir untuk direct. Semua memiliki assertion baru; assertion lama dipertahankan.

File tahap ini:

- [direct_voice_call.dart](../../packages/ranah_accessibility/lib/src/direct_voice_call.dart): status, opt-in, pembatas target, hasil dan fallback.
- [direct_call_settings.dart](../../packages/ranah_accessibility/lib/src/direct_call_settings.dart): toggle, loading, tooltip, status/error, refresh/lifecycle.
- [ranah_accessibility.dart](../../packages/ranah_accessibility/lib/ranah_accessibility.dart): ekspor adapter/pengaturan.
- [voice_call_request.dart](../../packages/ranah_accessibility/lib/src/voice_call_request.dart): mode snapshot, kategori dan request ID.
- [voice_navigation_sheet.dart](../../packages/ranah_accessibility/lib/src/voice_navigation_sheet.dart): panel lama, prompt/TTS, guard audio/sesi, konfirmasi dan hasil aktual.
- [MainActivity.kt](../../ranah_mobile/android/app/src/main/kotlin/com/example/ranah_mobile/MainActivity.kt): izin runtime, preferensi, emergency/capability guard, ACTION_CALL dan deduplikasi native.
- [AndroidManifest.xml](../../ranah_mobile/android/app/src/main/AndroidManifest.xml): CALL_PHONE, telephony optional dan query handler CALL.
- [main_shell.dart](../../ranah_mobile/lib/app/main_shell.dart): memasok adapter hanya pada Suara mobile.
- [menu_page.dart](../../ranah_mobile/lib/pages/menu_page.dart): menempatkan pengaturan pada Menu lama.
- [direct_voice_call_test.dart](../../packages/ranah_accessibility/test/direct_voice_call_test.dart) dan [voice_contact_flow_test.dart](../../packages/ranah_accessibility/test/voice_contact_flow_test.dart): tes adapter/pengaturan dan alur direct dengan mock.
- [test_helpers.dart](../../ranah_mobile/test/test_helpers.dart), main_shell_test.dart, voice_navigation_test.dart, news_integration_test.dart, contact_complaint_page_test.dart dan mitigation_page_test.dart dalam ranah_mobile/test: fixture callStatus; assertion fitur lama tetap utuh.
- [qa-report.mjs](../../scripts/qa-report.mjs): menangkap stderr Git pada pemindaian file agar warning CRLF tidak memutus runner PowerShell; menghapus klaim historis registrasi plugin dari laporan baru.
- Dokumentasi: README, IMPLEMENTATION_REPORT, DEVICE_TESTING serta VOICE_TEST_RESULTS, TEST_CASES, TEST_RESULTS, RUNNING_TESTS dan BUILD_WARNINGS dalam docs/qa. Daftar working tree lengkap dihasilkan pada TEST_RESULTS.

Hasil final per runner: [TEST_RESULTS](../qa/TEST_RESULTS.md). Matriks cakupan dan batas verifikasi: [VOICE_TEST_RESULTS](../qa/VOICE_TEST_RESULTS.md). Instruksi USB, IP laptop, nomor berizin, noise, offline, izin dan pencatatan latensi: [DEVICE_TESTING](DEVICE_TESTING.md). Android fisik, panggilan nyata, dialog izin nyata, audio Indonesia, iOS, dan GitHub Actions remote belum diuji pada tahap ini.

Hasil akhir: API 141 PASS; shared 175 PASS; web 137 PASS/9 SKIP; mobile 82 PASS/1 SKIP; browser 24 PASS. Total 559 PASS, 0 FAIL, 10 SKIP, naik 38 tes lulus dari checkpoint. Ketiga analyzer tanpa temuan, JavaScript build dan kompilasi Kotlin berhasil. Tidak ada panggilan sungguhan, APK/device test atau iOS build yang diklaim berhasil.

Bug fixture yang ditemukan pada regresi: callStatus belum dimock pada beberapa tes shell lama sehingga timer timeout tersisa saat tree ditutup. Perbaikan hanya melengkapi mock status di fixture, tidak mengubah assertion. Kegagalan reporter disebabkan warning CRLF Git yang dianggap error native oleh PowerShell; stdout/stderr Git kini ditangkap terpisah.

Build perantara juga menangkap penggunaan `const Semantics` yang tidak valid pada indikator loading; telah dikoreksi menjadi Semantics dengan child Text konstan. Revisi final diuji dalam putaran bersih setelah perubahan source dihentikan. Log kegagalan awal disimpan di qa-results/direct-call-initial-regression.log dan direct-call-build-before-const-fix.log; log Kotlin di direct-call-kotlin.log. Bukti gate UI dan kontras ada pada VOICE_TEST_RESULTS.

## Riwayat implementasi pada checkpoint

Tanggal: 4 Desember 2026. Tahap ini mengimplementasikan permintaan lanjutan audit, bukan lagi audit read-only. Tidak ada panggilan sungguhan, penghapusan database aplikasi, migrasi SQL, API AI berbayar, atau navbar Voice Assistant baru.

## Sebelum dan sesudah

| Kemampuan | Sebelum | Sesudah |
| --- | --- | --- |
| Navigasi | Kata kunci, frasa gunung sering ambigu | Intent bertipe, prioritas frasa, koreksi, negasi dan back; kompatibilitas parser lama |
| Kontak | Data statis nasional atau Padang | Nasional dan daerah bersama; tambah/edit/hapus pribadi/daerah, filter, cari, alias dan favorit |
| Suara ke kontak | Membuka halaman kontak saja | Cari nama/alias, pilih jika ambigu, baca/lihat tujuan, konfirmasi suara/tombol |
| Telepon | Pembatas 3?5 digit pada sejumlah jalur | Nomor pendek/panjang/+62/internasional secara sintaks; normalisasi tidak mengubah awalan |
| Konfirmasi | Belum ada pending voice call | Snapshot ID/nama/nomor, 30 detik, sekali konsumsi, batal/tutup/target berubah tidak dapat dipakai ulang |
| Audio | Potensi Future pembatalan menggantung | Batas tunggu cancel/stop/TTS; tidak memulai capture jika penghentian audio belum dapat dipastikan |
| Penyimpanan | Belum ada kontak tambahan | SharedPreferences lokal per perangkat/origin, namespace owner, antrean mutasi, gagal simpan mempertahankan form |
| Platform | Android dialer; web URI langsung | ACTION_DIAL Android, tel handler iOS/web, konfirmasi dan fallback nomor/salin |
| Kontak perangkat | Belum ada | Android ACTION_PICK, iOS ContactsUI dan browser Contact Picker jika didukung; opt-in, tidak membaca massal |

## UI dan penyimpanan

Panel Suara, ikon navbar, warna dasar, header, kartu kontak resmi, tab Pengaduan dan alur bisnis lama dipertahankan. Penambahan terbatas pada state/proses Suara, target konfirmasi, pilihan kontak/nomor, salin nomor, dan kontrol manajemen pada halaman Kontak Darurat. Form gagal simpan mempertahankan isian dan menolak simpan ganda selama proses.

Tidak mengubah backend, autentikasi, SQL, atau database aplikasi. Alur publik belum mempunyai akun pengguna umum; kontak tambahan lokal tidak otomatis tersinkron antarperangkat. Namespace owner teruji, tetapi bukan bukti implementasi autentikasi/otorisasi akun. SharedPreferences tidak terenkripsi. Rekaman suara/kontak pribadi tidak ditambahkan sebagai payload API.

## Hasil dan batas verifikasi

[Hasil per test dari runner](../qa/TEST_RESULTS.md) dan [penilaian ulang seluruh aspek audit](../qa/VOICE_TEST_RESULTS.md) menjadi rujukan angka akhir. Ketiga proyek Flutter dianalisis terpisah dari root monorepo. API diuji pada SQLite :memory:, E2E memakai database QA terpisah. Seluruh telepon dimock/dicegat. Build release JavaScript dan kompilasi Kotlin Android berhasil; warning upstream Wasm/TTS serta KGP dicatat, tidak disembunyikan.

Browser Chromium desktop dan Pixel 7 emulasi menjalankan alur nyata aplikasi dengan Web Speech palsu. Bukti ini memvalidasi integrasi/transisi, bukan akurasi audio atau dialer perangkat. Screenshot berada di qa-results/contacts-desktop.png, contacts-mobile.png, voice-desktop.png, voice-mobile.png; HTML report pada playwright-report/index.html.

Swift adapter iOS mengikuti API ContactsUI dan FlutterImplicitEngineBridge. Build iOS dan perilaku iPhone belum diuji karena tidak tersedia macOS/Xcode. Phone dialer/picker Android pada HP fisik, STT/TTS akustik, offline recognition, TalkBack/VoiceOver, dan GitHub Actions remote juga belum terverifikasi.

Tidak ada korpus audio berlabel dalam proyek/tugas ini. Tidak melaporkan WER/CER, akurasi STT, keberhasilan pemilihan kontak akustik, salah tujuan, atau latensi median/p95 berdasarkan asumsi. Skor dalam laporan QA adalah penilaian kelengkapan implementasi dan tes.

Semua perintah, sinonim, aturan nomor, sumber file/fungsi dan batas tindakan dijelaskan dalam [README Suara](README.md). Demonstrasi tetap menggunakan npm run test:e2e:ui, npm run test:e2e:headed, npm run test:e2e:report.

## File tahap checkpoint sebelumnya

- [docs/qa/ANDROID_MANUAL_CHECKLIST.md](../../docs/qa/ANDROID_MANUAL_CHECKLIST.md)
- [docs/qa/BUILD_WARNINGS.md](../../docs/qa/BUILD_WARNINGS.md)
- [docs/qa/RUNNING_TESTS.md](../../docs/qa/RUNNING_TESTS.md)
- [docs/qa/TEST_CASES.md](../../docs/qa/TEST_CASES.md)
- [docs/qa/TEST_PLAN.md](../../docs/qa/TEST_PLAN.md)
- [docs/qa/TEST_RESULTS.md](../../docs/qa/TEST_RESULTS.md)
- [docs/qa/TOOLTIPS.md](../../docs/qa/TOOLTIPS.md)
- [docs/qa/VALIDATION_RULES.md](../../docs/qa/VALIDATION_RULES.md)
- [docs/qa/VOICE_TEST_RESULTS.md](../../docs/qa/VOICE_TEST_RESULTS.md)
- [docs/voice/IMPLEMENTATION_REPORT.md](../../docs/voice/IMPLEMENTATION_REPORT.md)
- [docs/voice/README.md](../../docs/voice/README.md)
- [packages/ranah_accessibility/lib/ranah_accessibility.dart](../../packages/ranah_accessibility/lib/ranah_accessibility.dart)
- [packages/ranah_accessibility/lib/src/contact_management.dart](../../packages/ranah_accessibility/lib/src/contact_management.dart)
- [packages/ranah_accessibility/lib/src/contact_repository.dart](../../packages/ranah_accessibility/lib/src/contact_repository.dart)
- [packages/ranah_accessibility/lib/src/device_contact_picker.dart](../../packages/ranah_accessibility/lib/src/device_contact_picker.dart)
- [packages/ranah_accessibility/lib/src/device_contact_picker_stub.dart](../../packages/ranah_accessibility/lib/src/device_contact_picker_stub.dart)
- [packages/ranah_accessibility/lib/src/device_contact_picker_web.dart](../../packages/ranah_accessibility/lib/src/device_contact_picker_web.dart)
- [packages/ranah_accessibility/lib/src/emergency_contacts_card.dart](../../packages/ranah_accessibility/lib/src/emergency_contacts_card.dart)
- [packages/ranah_accessibility/lib/src/phone_actions.dart](../../packages/ranah_accessibility/lib/src/phone_actions.dart)
- [packages/ranah_accessibility/lib/src/phone_number.dart](../../packages/ranah_accessibility/lib/src/phone_number.dart)
- [packages/ranah_accessibility/lib/src/voice_call_request.dart](../../packages/ranah_accessibility/lib/src/voice_call_request.dart)
- [packages/ranah_accessibility/lib/src/voice_command.dart](../../packages/ranah_accessibility/lib/src/voice_command.dart)
- [packages/ranah_accessibility/lib/src/voice_engine.dart](../../packages/ranah_accessibility/lib/src/voice_engine.dart)
- [packages/ranah_accessibility/lib/src/voice_microphone.dart](../../packages/ranah_accessibility/lib/src/voice_microphone.dart)
- [packages/ranah_accessibility/lib/src/voice_navigation_sheet.dart](../../packages/ranah_accessibility/lib/src/voice_navigation_sheet.dart)
- [packages/ranah_accessibility/test/contact_management_test.dart](../../packages/ranah_accessibility/test/contact_management_test.dart)
- [packages/ranah_accessibility/test/contact_repository_test.dart](../../packages/ranah_accessibility/test/contact_repository_test.dart)
- [packages/ranah_accessibility/test/device_contact_picker_test.dart](../../packages/ranah_accessibility/test/device_contact_picker_test.dart)
- [packages/ranah_accessibility/test/phone_number_test.dart](../../packages/ranah_accessibility/test/phone_number_test.dart)
- [packages/ranah_accessibility/test/voice_contact_flow_test.dart](../../packages/ranah_accessibility/test/voice_contact_flow_test.dart)
- [packages/ranah_accessibility/test/voice_intent_test.dart](../../packages/ranah_accessibility/test/voice_intent_test.dart)
- [ranah_mobile/android/app/src/main/kotlin/com/example/ranah_mobile/MainActivity.kt](../../ranah_mobile/android/app/src/main/kotlin/com/example/ranah_mobile/MainActivity.kt)
- [ranah_mobile/ios/Runner/AppDelegate.swift](../../ranah_mobile/ios/Runner/AppDelegate.swift)
- [ranah_mobile/lib/app/main_shell.dart](../../ranah_mobile/lib/app/main_shell.dart)
- [ranah_mobile/lib/data/sample_emergency_contacts.dart](../../ranah_mobile/lib/data/sample_emergency_contacts.dart)
- [ranah_mobile/lib/pages/contact_complaint_page.dart](../../ranah_mobile/lib/pages/contact_complaint_page.dart)
- [ranah_mobile/lib/services/phone_dialer.dart](../../ranah_mobile/lib/services/phone_dialer.dart)
- [ranah_mobile/test/voice_navigation_test.dart](../../ranah_mobile/test/voice_navigation_test.dart)
- [ranah_web/lib/app/ranah_app.dart](../../ranah_web/lib/app/ranah_app.dart)
- [ranah_web/lib/data/emergency_contacts.dart](../../ranah_web/lib/data/emergency_contacts.dart)
- [ranah_web/lib/pages/emergency_contacts_page.dart](../../ranah_web/lib/pages/emergency_contacts_page.dart)
- [ranah_web/lib/utils/emergency_call.dart](../../ranah_web/lib/utils/emergency_call.dart)
- [ranah_web/lib/utils/emergency_call_stub.dart](../../ranah_web/lib/utils/emergency_call_stub.dart)
- [ranah_web/lib/utils/emergency_call_web.dart](../../ranah_web/lib/utils/emergency_call_web.dart)
- [ranah_web/test/widget_test.dart](../../ranah_web/test/widget_test.dart)
- [scripts/qa-report.mjs](../../scripts/qa-report.mjs)
- [scripts/qa.ps1](../../scripts/qa.ps1)
- [tests/e2e/voice-contacts.spec.js](../../tests/e2e/voice-contacts.spec.js)
