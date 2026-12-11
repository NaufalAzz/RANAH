# Perbaikan STT Android, 6 Desember 2026

## Penyebab dan batas bukti

Pesan lama berasal dari `DeviceVoiceEngine.listen`, sebelum permintaan pengenalan dikirim. Kode hanya menerima locale yang setelah normalisasi berawalan `id`. Tag lama Java `in` tidak cocok. Daftar kosong, kegagalan enumerasi, atau daftar yang tidak lengkap juga menghentikan proses lebih awal. Karena itu pesan tersebut tidak membuktikan layanan perangkat menolak Bahasa Indonesia. Penyebab spesifik daftar bahasa pada Samsung harus dibedakan dari cacat pemeriksaan yang terbukti pada source.

Audit source dependency terkunci menemukan masalah cakupan metadata: `SpeechToTextPlugin.kt`, fungsi `locales`, pada Android >=33 dan izin mikrofon diberikan membuat **on-device recognizer** lalu mengambil `RecognitionSupport.supportedOnDeviceLanguages`. Sementara permintaan RANAH memakai `onDevice:false`. Daftar on-device tersebut tidak membuktikan seluruh kemampuan layanan pengenalan default. `LanguageDetailsChecker.createResponse` juga menyertakan locale sistem dan membentuk ID dari `Locale.language`/`country`, sehingga tag legacy/pemisah perlu ditangani. Pada cabang query ini, `onError` hanya menghancurkan recognizer tanpa menyelesaikan result; cabang tidak tersedia juga dapat tidak membalas. Timeout enumerasi tiga detik di RANAH menghindari UI tertahan oleh metadata tersebut. Source Pub cache dibaca, tidak diubah. Ini temuan source, bukan rekaman daftar locale Samsung.

Manifest sudah memuat `RECORD_AUDIO` dan query `android.speech.RecognitionService`. Pemeriksaan ADB menemukan Samsung SM-A366B, Android 17/API 37, izin mikrofon aplikasi diberikan. Layanan aktif adalah `com.google.android.tts/com.google.android.apps.speech.tts.googletts.service.GoogleTTSRecognitionService`. Query layanan juga menemukan `com.google.android.as/com.google.android.apps.miphone.aiai.app.AiAiSpeechRecognitionService`. Ini membuktikan layanan terpasang, bukan akurasi pengenalan atau dukungan offline.

## Implementasi

- `packages/ranah_accessibility/lib/src/voice_recognition_failure.dart`: pencocokan bahasa `id`/`in`, separator dan kapitalisasi, preferensi wilayah Indonesia, serta klasifikasi kegagalan. Tag dari layanan dipertahankan untuk permintaan aktual; string seperti `identity` tidak diterima.
- `packages/ranah_accessibility/lib/src/voice_engine.dart`: enumerasi bersifat informatif. Jika tidak menemukan Indonesia atau enumerasi gagal/melewati tiga detik, kirim satu permintaan eksplisit `id-ID`. Tidak memakai bahasa Inggris sebagai fallback. Inisialisasi dan startup dibatasi delapan detik; permintaan memakai `onDevice:false`, durasi dengar 30 detik dan jeda empat detik. Mode ini tidak menjamin offline.
- `packages/ranah_accessibility/lib/src/voice_navigation_sheet.dart`: panel lama menampilkan pesan persiapan dan kegagalan sesuai sebab, tombol Coba lagi dan pengaturan Android yang relevan. Navigasi manual dan Kontak Darurat tetap tersedia. Membuka pengaturan menghentikan sesi/panggilan tertunda dahulu.
- `ranah_mobile/android/app/src/main/kotlin/com/example/ranah_mobile/MainActivity.kt`: channel `ranah/speech_support` memeriksa ketersediaan layanan/izin dan membuka pengaturan sistem. Handler telepon dan vault tidak diubah.
- `packages/ranah_accessibility/test/device_voice_engine_test.dart`: regresi locale, error, retry, timeout, lifecycle, privasi log dan tindakan pemulihan melalui fake SDK/channel. Semua tindakan telepon pada suite tetap mock.
- `scripts/qa-report.mjs`: memperbaiki rujukan status perangkat agar checkpoint ADB/build/install/ucapan terpisah dari checklist menyeluruh. Cara menghitung PASS/SKIP tetap sama.

Dokumentasi terkait diperbarui pada `docs/voice/{README,DEVICE_TESTING,ANDROID_STT_FIX}.md` dan `docs/qa/{ANDROID_MANUAL_CHECKLIST,BUILD_WARNINGS,RUNNING_TESTS,TEST_CASES,TEST_RESULTS,VALIDATION_RULES,VOICE_TEST_RESULTS}.md`. [TEST_RESULTS](../qa/TEST_RESULTS.md#file-dalam-working-tree) memuat daftar working tree dari Git.

Dependency tetap `speech_to_text` 7.5.0 dan `flutter_tts` 4.2.5. Tidak mengubah manifest, backend, database, navbar, parser perintah, kontak, default ACTION_DIAL, opt-in ACTION_CALL maupun masa konfirmasi 30 detik.

`error_language_not_supported` dibedakan dari `error_language_unavailable`: yang kedua dapat berarti bahasa didukung namun paketnya belum tersedia. Permission, network, audio, timeout, no-match, busy, layanan dan inisialisasi juga memiliki penjelasan terpisah. Rujukan: [Android SpeechRecognizer](https://developer.android.com/reference/android/speech/SpeechRecognizer). Enumerasi yang gagal menampilkan pesan persiapan, bukan vonis tidak mendukung.

## Diagnostik tanpa data pribadi

Build debug mencatat awalan `[RANAH/STT]`: hasil boolean inisialisasi, tag locale yang lolos pola bahasa, locale terpilih, status listening/notListening/done, tanda partial/final dan kategori/kode error yang dikenal. Kode tidak dikenal disamarkan. Logging SDK dinonaktifkan. Tidak mencatat audio, transkrip, label locale, nama atau nomor kontak. Log ini tidak tersedia pada release.

Ambil hanya awalan tersebut dari proses aplikasi, sesudah pengguna menyetujui percobaan ucapan:

```powershell
$adb = "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe"
$ranahPid = (& $adb shell pidof com.example.ranah_mobile).Trim()
& $adb logcat --pid=$ranahPid -d -s flutter:I |
  Select-String '\[RANAH/STT\]'
```

## Menjalankan ulang

API laptop saat pemeriksaan mendengarkan port 8000. Untuk Samsung yang tersambung USB gunakan reverse port; alamat Wi-Fi laptop dapat berubah.

```powershell
cd C:\laragon\www\RANAH
$adb = "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe"
& $adb reverse tcp:8000 tcp:8000
cd ranah_mobile
$ranahDevice = 'ID_DARI_FLUTTER_DEVICES'
flutter run -d $ranahDevice --dart-define=RANAH_API_BASE_URL=http://127.0.0.1:8000/api
```

Ganti ID perangkat dengan hasil `flutter devices`. Perubahan Kotlin memerlukan build/install ulang; hot restart saja tidak memperbarui native. Jangan uninstall atau clear data untuk menguji perbaikan ini.

Build bertahap dengan batas RAM, setelah semua proses pengujian Flutter selesai:

```powershell
cd C:\laragon\www\RANAH\ranah_mobile\android
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$sttDefine = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('RANAH_API_BASE_URL=http://127.0.0.1:8000/api'))
.\gradlew.bat :app:assembleDebug --offline `
  '-Ptarget-platform=android-arm64' "-Pdart-defines=$sttDefine"
```

`--offline` membutuhkan dependency Gradle yang sudah tersimpan; bila cache belum lengkap, siapkan dependency terlebih dahulu. Untuk build berikutnya perintah di atas memakai profil memori proyek persisten, tanpa override JVM lama. Konfigurasi dan hasil build sesudah optimasi memori ada pada [ANDROID_MEMORY](../qa/ANDROID_MEMORY.md); hasil STT pukul 16:38 di bawah tetap merupakan checkpoint historis. Periksa timestamp/hash APK yang baru sebelum memasang. APK hasil `assembleDebug` berada di `ranah_mobile/build/app/outputs/apk/debug/app-debug.apk`.

Untuk membuka ulang APK yang sudah terpasang tanpa build:

```powershell
$adb = "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe"
& $adb reverse tcp:8000 tcp:8000
& $adb shell am start -n com.example.ranah_mobile/.MainActivity
```

## Checklist ucapan nyata

1. Buka panel Suara, tekan Mulai bicara. Jika diminta, berikan izin mikrofon. Tunggu status mendengarkan, lalu ucapkan **buka peta**. Catat apakah halaman Peta terbuka dan apakah ada error layanan.
2. Ulangi dengan **buka berita** dan **batal**, lalu buka ulang panel untuk memeriksa sesi berikutnya. Jangan memakai kontak pribadi sebagai bahan log.
3. Tutup panel/pindah aplikasi saat menyiapkan mikrofon; pastikan tidak ada sesi terlambat. Coba penolakan izin pada perangkat uji hanya jika pengguna bersedia; periksa Coba lagi/pengaturan/manual.
4. Offline dan paket bahasa perlu diuji terpisah. Uji Samsung ini tidak mewakili Xiaomi/Oppo/Vivo/Realme maupun semua layanan Android.
5. Tidak melakukan panggilan sungguhan ke nomor darurat. Parser atau mock PASS tidak membuktikan akurasi mikrofon, TTS fisik atau keberhasilan panggilan.

## Hasil aktual

Regresi Flutter 6 Desember 2026 selesai berurutan. Ketiga analyzer bersih. Shared **241 PASS**, web **137 PASS/9 SKIP**, mobile **82 PASS/1 SKIP**, seluruh event akhir `success:true`. Total Flutter **460 PASS, 0 FAIL, 10 SKIP**. Tambahan 44 kasus tidak menghapus atau melemahkan tes lama. Sepuluh SKIP legacy tetap belum terverifikasi, lihat [MAP_SKIP_AUDIT](../qa/MAP_SKIP_AUDIT.md).

Putaran fokus terakhir juga **44 PASS** setelah tambahan assertion pada 390px/teks 200% untuk retry/pengaturan; analyzer shared diperiksa ulang dan bersih. Putaran fokus adalah subset shared, tidak dihitung dua kali. Bukti runner: `qa-results/shared.jsonl`, `web.jsonl`, `mobile.jsonl`; log fokus/analyzer disalin ke `qa-results/stt-focused.log` dan `stt-final-analyze.log` saat finalisasi.

Regresi API aktual juga **141 PASS / 1.575 assertion** pada SQLite uji terisolasi, durasi runner 40.045 ms. Build web JavaScript berhasil, kompilasi 168,9 detik; CupertinoIcons.ttf tersedia dan di-tree-shake menjadi 1.472 byte. Warning Wasm `flutter_tts` tetap ada, target Wasm belum dinyatakan didukung.

Putaran browser terakhir selesai sekitar **16:56 WIB**, **28 PASS**, nol gagal/flaky, durasi **11,0 menit**, satu worker, Chromium desktop 1280x900 dan Pixel 7 emulasi 412x839. Semua telepon mock; fixture peta/layanan tidak membuktikan ketersediaan layanan eksternal nyata. Hasil `qa-results/e2e.json`, log `stt-browser.log`, HTML `playwright-report/index.html`.

| Kategori, diperiksa ulang 6 Desember 2026 | PASS | FAIL | SKIP |
| --- | ---: | ---: | ---: |
| API | 141 | 0 | 0 |
| Shared | 241 | 0 | 0 |
| Web | 137 | 0 | 9 |
| Mobile | 82 | 0 | 1 |
| Browser | 28 | 0 | 0 |
| Total unik | **629** | **0** | **10** |

Baseline 585 PASS bertambah 44; total **639 kasus**. Tidak menghapus kasus lama atau menghitung SKIP sebagai PASS. Pengujian diselesaikan per kategori secara berurutan. iOS dan GitHub Actions tidak dijalankan pada tahap ini.

Pemeriksaan ADB di atas sudah dilakukan, bukti `qa-results/stt-device.json`. Build Android **berhasil dalam 4m49s**, 271 task (28 dieksekusi, 243 up-to-date), heap 1536 MB/768 MB metaspace/satu worker, tanpa OOM. Warning Gradle/Kotlin/API deprecated tetap ada; tidak menyembunyikan atau menganggapnya sebagai hasil STT. Bukti `qa-results/stt-android-build.log`.

APK 144.102.784 byte dibuat 6 Desember 2026 pukul 16:38:53 WIB. SHA-256 `D500A1AE6B2336F8756C837E1BB21439BA27CC35320408032854C56F1A75ADEF`. Lokasi native dan `build/app/outputs/flutter-apk/app-debug.apk` sama-sama sudah diperbarui. `adb install -r` melaporkan **Success**, `lastUpdateTime` perangkat 16:40:05. Aplikasi dibuka kembali melalui MainActivity, proses terdeteksi. Tidak uninstall/clear data. API memakai reverse USB port 8000; tidak mengganti server/backend. Bukti `qa-results/stt-apk.json`.

Pengguna sudah bersedia menguji dan diminta menekan Suara/Mulai bicara lalu mengucapkan **buka peta** setelah APK terpasang. Hasil inisialisasi, locale, status dan error hanya dapat diperoleh setelah sesi itu dimulai. Sampai hasil dicatat, jangan menyimpulkan pengenalan ucapan, akurasi, latensi, TTS fisik, offline, vendor lain atau panggilan berhasil. Tidak melakukan panggilan nyata.

Pada checkpoint final belum ada sesi `[RANAH/STT]` yang teramati dari proses APK baru dan pengguna belum melaporkan hasil ucapan. **Hasil inisialisasi STT aktual, daftar locale SDK, locale terpilih, status pengenalan dan error engine perangkat: belum diperoleh/belum terverifikasi.** Konfigurasi layanan/izin, build, install dan proses aplikasi sudah diperiksa; ini tidak menggantikan percobaan ucapan.

## Delivery Gate Anti-Slop untuk perubahan panel

Lingkup gate adalah delta pesan/tindakan pemulihan; bukan audit visual baru seluruh aplikasi. Direction dari pengguna: pertahankan panel lama. Design read: panel navy dengan aksen cyan, mikrofon sebagai fokus, status proses diikuti tindakan pemulihan. Dials **ENERGY 2 / RHYTHM 2 / MOTION 1** tetap: warna, spacing, tipografi, motif mikrofon dan reduced motion memakai implementasi lama. Tidak membuat aset.

| Aturan | Status dan bukti |
| --- | --- |
| R-01 | PASS: tidak menambah gradient/glow; panel lama dipertahankan sesuai batas pengguna. |
| R-02 | PASS: pesan baru tidak memakai em dash atau copy promosi. |
| R-03 | PASS: dua widget recovery diuji 390px/teks 200%, tanpa exception; kontrol dijangkau dengan scroll. |
| R-04 | PASS: ikon settings_outlined menjelaskan tujuan tombol pengaturan, memakai Material yang sudah digunakan. |
| R-05 | PASS: tidak menambah halaman/section template. |
| R-06 | PASS: tidak menambah font atau label uppercase; tipografi lama dipakai. |
| R-07 | PASS: tidak menambah pola/grid dekoratif. |
| R-08 | PASS: tidak menambah panah dekoratif. |
| R-09 | PASS: tidak menambah badge. |
| R-10 | PASS: tidak menambah glassmorphism. |
| R-11 | PASS: memakai TextButton/FilledButton lama, tidak mengubah radius global. |
| R-12 | PASS: tidak menambah shadow. |
| R-13 | PASS: tidak menambah glow. |
| R-14 | PASS: tidak menambah kartu. |
| R-15 | PASS: Coba lagi dan Buka pengaturan izin/layanan menyebut tindakan nyata. |
| R-16 | PASS: copy menerangkan sebab dan pemulihan, tanpa jargon promosi. |
| R-17 | PASS: tidak menambah statistik UI; angka QA berasal dari runner/artifact. |
| R-18 | PASS: tidak ada testimonial atau identitas fiktif baru. |
| R-19 | PASS: tidak menambah animasi; indikator mikrofon lama mengikuti state capture. |
| R-20 | PASS: panel Suara RANAH lama dan konteks kontak/navigasi dipertahankan. |
| R-21 | PASS: tidak memaksakan tema atau menambah toggle tema. |
| R-22 | PASS: tidak menambah ilustrasi. |
| R-23 | PASS: tidak membuat aset/navbar; arah mempertahankan desain berasal dari pengguna. |
| R-24 | PASS: tidak mengubah tujuan/navbar. |
| R-25 | PASS: contrast-check.py mengukur settings #9FDCE6 pada warna gradient paling terang #153D58 sebesar 7,53:1; tombol utama #0C2B45/#8DE5EC 10,06:1. |
| R-26 | PASS: widget menekan retry/pengaturan, termasuk kegagalan pengaturan; engine retry memakai sesi baru. |
| R-27 | PASS: persiapan/listening/error dibedakan; error tidak dianggap sukses. |
| R-28 | PASS: tidak menambah FAQ. |
| R-29 | PASS: memakai token warna lama, tanpa aksen baru. |
| R-30 | PASS: tidak meniru produk lain atau merombak panel. |
| R-31 | PASS: tombol pengaturan hanya tampil saat error native, agar pengguna dapat memulihkan sebab kegagalan. |
| R-32 | PASS: kontrol tetap tombol Material bernama dengan focus/keyboard bawaan; tidak menambah gesture-only control. Regresi keyboard `direct_voice_call_test.dart` dan `ranah_tooltip_test.dart` lulus. |
| R-33 | PASS: perubahan ditulis langsung di Dart/Kotlin melalui patch, tanpa rewrite UI dari script eksternal. |
| R-34 | PASS: tidak mengubah tema. |
| R-35 | PASS: build APK berhasil dan dipasang; widget menekan kontrol baru/retry. Pembukaan Settings OS nyata belum dinyatakan berhasil. |
| R-36 | PASS: batas mock, ADB, build dan ucapan dipisahkan; tidak ada klaim akurasi/panggilan. |
| R-37 | PASS: direction mempertahankan panel dan dials ditulis di atas. |
| R-38 | PASS: fixture hanya dipakai pada test; tidak menambah kontak/fakta layanan produksi. |
| R-39 | PASS: TextButton.icon berlabel, status memakai liveRegion lama, busy/reduced motion tetap; widget recovery teks 200% lulus. TalkBack fisik belum diuji. |
| R-40 | PASS: tidak menambah media/script pihak ketiga atau angka performa tanpa pengukuran. |
| L-1 Dials | PASS: ENERGY 2 / RHYTHM 2 / MOTION 1 ditulis di atas. |
| L-2 Konsistensi | PASS: tidak mengubah warna/layout/animasi panel; hanya status dan tindakan pemulihan. |
| L-3 Fokus | PASS: mikrofon tetap fokus utama; tombol pengaturan tampil hanya pada error. |
| L-4 Whitespace | PASS: padding dan jarak panel lama tetap; recovery berada setelah tombol utama. |
| L-5 Aksen | PASS: cyan lama dipakai sebagai aksen pengaturan, tanpa warna baru. |
| L-6 Motif | PASS: mikrofon/status suara tetap menjadi motif panel Suara RANAH. |
| L-7 Design Read | PASS: arah dan pembacaan panel ditulis di atas sesuai instruksi mempertahankan desain. |
| C-1 | PASS: pesan dan tindakan ditambahkan untuk sebab STT yang sebelumnya tercampur. |
| C-2 | PASS: tombol baru diuji dengan channel fake; tidak ada kontrol tanpa handler. |
| C-3 | PASS: tidak menambah section pengisi. |
| C-4 | PASS: error/retry/timeout/cancel serta kontrol pada 390px/200% lulus widget; batas OS/OEM tetap dicatat. |
| C-5 | PASS: fakta perangkat dari ADB, hasil QA dari runner, hasil ucapan menunggu pengguna. |
