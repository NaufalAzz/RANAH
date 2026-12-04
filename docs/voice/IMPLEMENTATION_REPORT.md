# Laporan implementasi Suara dan kontak RANAH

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

## File yang diubah atau ditambahkan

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
