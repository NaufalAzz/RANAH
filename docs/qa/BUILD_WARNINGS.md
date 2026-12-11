# Evaluasi peringatan build dan suara

Optimasi memori Android 6 Desember 2026: kompilasi Kotlin dan APK melalui Flutter berhasil memakai heap 1536 MiB, metaspace 512 MiB, code cache 128 MiB, CPU 2, worker 1, parallel/daemon persisten nonaktif, dan Kotlin in-process. Flag JVM efektif diperiksa lewat audit Gradle dan `jcmd`; tidak mengganti dependency atau menyembunyikan warning kompatibilitas. Penjelasan crash native, prioritas konfigurasi global, waktu/artefak build dan batas verifikasi: [ANDROID_MEMORY](ANDROID_MEMORY.md).

Perbaikan STT Android 6 Desember 2026 tidak mengganti dependency dan tidak mengubah target Wasm/TTS. Masalah penolakan locale sebelum mendengarkan beserta hasil Samsung/build Android dicatat di [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md). Warning kompilasi dan hasil pengenalan perangkat harus dinilai terpisah.

Tahap privasi: adapter Android tetap menggunakan `createConfirmDeviceCredentialIntent`/`startActivityForResult` sebagai dialog kredensial OS tanpa dependency baru. API kompatibilitas ini dapat menghasilkan warning deprecated; bukan bukti autentikasi fisik berhasil. Pemeriksaan key hilang menolak dekripsi dan mempertahankan ciphertext. Tidak menonaktifkan warning, mengganti plugin TTS, atau mengklaim dukungan Wasm/iOS dari kompilasi Kotlin. Threat model: [CONTACT_PRIVACY](../voice/CONTACT_PRIVACY.md).

## Wasm dan flutter_tts

Versi terkunci `flutter_tts` adalah 4.2.5. Dry run Wasm pada build Flutter web menunjukkan `invalid_runtime_check_with_js_interop_types` di callback `onBoundary`: `event['charIndex'] as int`, `event['name'] as String`, dan `utterance['text'] as String`. Nilainya bertipe JavaScript; cast langsung ke tipe Dart tidak benar untuk target Wasm.

Pemeriksaan [source upstream](https://github.com/dlutton/flutter_tts/blob/master/lib/flutter_tts_web.dart) pada sesi ini masih menemukan pola tersebut. [Rilis paket](https://pub.dev/packages/flutter_tts) yang diperiksa adalah 4.2.5. Tidak ada upgrade yang terbukti menyelesaikan masalah ini pada sesi ini.

Target QA yang dijalankan adalah release **JavaScript**, bukan Wasm. Peringatan tidak disembunyikan dengan `--no-wasm-dry-run`, tidak menghapus TTS, tidak memodifikasi Pub cache, dan tidak mengganti plugin atau membuat fork untuk finalisasi ini. Wasm belum siap diklaim didukung; migrasi dependensi dan interop perlu pekerjaan terpisah dengan pengujian suara nyata. Selain itu adapter lokasi web saat ini memilih implementasi lewat `dart.library.html`; kompatibilitas geolokasi Wasm juga belum terverifikasi.

Build JavaScript dan tes aksesibilitas/voice dengan fake tidak membuktikan speaker, mikrofon, daftar bahasa atau engine TTS Android nyata bekerja. Lakukan A20 pada [checklist fisik](ANDROID_MANUAL_CHECKLIST.md). Panduan target Wasm: [Flutter WebAssembly](https://docs.flutter.dev/platform-integration/web/wasm).

## Font Cupertino

Build awal mengharapkan font `packages/cupertino_icons/CupertinoIcons`, tetapi asset hanya menyediakan MaterialIcons. App tidak memiliki penggunaan CupertinoIcons eksplisit di source sendiri; referensi tetap dapat masuk melalui widget adaptif Flutter yang dipakai aplikasi.

Menambahkan dependensi aset `cupertino_icons: ^1.0.8` pada paket bersama membuat font tersedia pada kedua aplikasi tanpa mengubah ikon, tema, layout atau widget. Resolver memilih 1.0.9 dan ketiga pubspec.lock diperbarui. Ini mengikuti [kontrak CupertinoIcons](https://api.flutter.dev/flutter/cupertino/CupertinoIcons-class.html) yang mengharuskan paket font. Build release JavaScript sesudah perbaikan berhasil: log mencatat CupertinoIcons.ttf disertakan dan di-tree-shake menjadi 1.472 byte; peringatan font yang hilang tidak muncul lagi. Bukti `qa-results/full-run.txt` dirangkum dalam [TEST_RESULTS.md](TEST_RESULTS.md). Ini tidak menjadi klaim pengujian semua ikon/iOS fisik.

## Pemeriksaan ulang implementasi suara 4 Desember 2026

Release JavaScript kembali berhasil. Dry-run Wasm masih menunjukkan cast interop upstream flutter_tts 4.2.5; dependensi dipertahankan sesuai instruksi dan peringatan tidak disembunyikan. CupertinoIcons.ttf tersedia dan tree-shaking normal. Kompilasi Kotlin debug dialer/picker berhasil; Gradle memperingatkan konfigurasi KGP/DSL lama dan kompatibilitas Gradle 10. Tidak mengganti arsitektur build/dependensi untuk menutupi warning. iOS build dan engine suara fisik belum diuji. Lihat [hasil suara](VOICE_TEST_RESULTS.md).

## Tahap ACTION_CALL

Kompilasi Kotlin final berhasil dengan dua warning API deprecated pada cabang kompatibilitas: `isVoiceCapable` untuk Android sebelum API 35, dan `PhoneNumberUtils.isEmergencyNumber` sebelum API 29. Cabang baru memakai `isDeviceVoiceCapable` dan `TelephonyManager.isEmergencyNumber`. Tidak menekan warning dengan suppression atau menaikkan minSdk hanya untuk menghilangkannya. Pemeriksaan kemampuan/emergency yang gagal menolak direct dan memilih jalur aman; dukungan operator/SIM tetap perlu perangkat nyata.
