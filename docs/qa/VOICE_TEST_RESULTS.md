# QA Suara dan kontak RANAH

## Perbaikan STT Android, 6 Desember 2026

Ketiga analyzer bersih; regresi Flutter aktual: shared 241 PASS, web 137 PASS/9 SKIP, mobile 82 PASS/1 SKIP. Total Flutter **460 PASS, 0 FAIL, 10 SKIP**. Sebanyak 44 kasus baru mencakup locale `id`/`in`, daftar tidak lengkap/gagal/timeout, error sesuai sebab, retry/cancel/startup timeout, pemulihan dan privasi log. Putaran fokus terakhir 44 PASS juga memeriksa tombol pada 390px/teks 200%; dihitung satu kali dalam shared.

Regresi lengkap tahap ini selesai sekitar 16:56 WIB: API 141 PASS/1.575 assertion dan Chromium desktop/Pixel 7 emulasi 28 PASS (11,0 menit, nol flaky). Gabungan **639 kasus unik: 629 PASS, 0 FAIL, 10 SKIP**, bertambah 44 dari baseline 585. Build JavaScript dan APK Android berhasil. Hasil browser adalah putaran baru, bukan artifact historis. Seluruh panggilan otomatis mock. iOS/GitHub Actions tidak dijalankan.

Samsung SM-A366B benar-benar diperiksa lewat ADB: Android 17/API 37, mikrofon diberikan dan layanan Google terdeteksi. APK baru berhasil dibangun dalam 4m49s dan dipasang melalui `adb install -r` tanpa menghapus data. Ini belum membuktikan ucapan atau offline berhasil. Root cause source, file berubah, locale aktual bila diperoleh, build, Delivery Gate per aturan dan hasil ucapan pengguna: [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md). Bukti `qa-results/stt-*` dan tiga runner Flutter. Angka baseline privasi di bawah tetap merupakan checkpoint historis.

## Tahap privasi kontak

Regresi akhir selesai 4 Desember 2026 sekitar 21.00 WIB: **595 kasus unik, 585 PASS, 0 FAIL, 10 SKIP**. Tambahan 26 kasus dari baseline 559 PASS terdiri dari 22 shared dan empat browser; tidak menghapus tes lama atau mengurangi assertion bisnis. Sepuluh SKIP legacy tetap belum terverifikasi, dengan alasan pada [MAP_SKIP_AUDIT](MAP_SKIP_AUDIT.md). Tabel ACTION_CALL di bawah merupakan checkpoint historis, bukan hasil privasi. Mekanisme penyimpanan sebelum/sesudah, risiko sisa, daftar file dan pemeriksaan perangkat ada pada [CONTACT_PRIVACY](../voice/CONTACT_PRIVACY.md).

| Pemeriksaan akhir | PASS | FAIL | SKIP |
| --- | ---: | ---: | ---: |
| API, SQLite :memory: | 141 | 0 | 0 |
| Shared | 197 | 0 | 0 |
| Web | 137 | 0 | 9 |
| Mobile | 82 | 0 | 1 |
| Chromium desktop dan Pixel 7 emulasi | 28 | 0 | 0 |

Regresi diselesaikan per kategori setelah koreksi: ketiga analyzer bersih, ketiga suite Flutter memiliki event akhir success:true, build release JavaScript berhasil, dan kompilasi Kotlin Android berhasil (117 task, 2m47s). Putaran browser terakhir lengkap: 28 lulus, nol flaky, 8,2 menit. Semua tindakan telepon dimock. Log akhir: qa-results/privacy-flutter.log, privacy-build.log, privacy-kotlin.log, privacy-browser.log; artifact runner utama dan playwright-report/index.html telah diperbarui. Kegagalan awal lint/scroll disimpan sebagai log terpisah, bukan diedit menjadi PASS. Hasil per kasus: [TEST_RESULTS](TEST_RESULTS.md).

Wasm dry-run tetap memperingatkan interop upstream flutter_tts; target JavaScript berhasil. Font Cupertino tersedia. Android masih memberi warning kompatibilitas API/Gradle; tidak menaikkan SDK/mengganti dependency atau menyembunyikan warning untuk mengklaim berhasil. Penjelasan pada [BUILD_WARNINGS](BUILD_WARNINGS.md).

Tambahan 22 kasus shared menguji isolasi/persistensi container, hapus dengan konfirmasi dan kegagalan tulis, kredensial palsu batal/gagal, lock/unlock/dua menit, kontak resmi saat terkunci, pencarian/editor/dialog manual, pembatalan target suara lama, serta migrasi readback dan cleanup terputus. Seluruhnya memakai fake; tidak menjalankan Keystore, Keychain, atau dialog kredensial OS nyata.

Empat kasus browser baru merupakan QA-P01/QA-P02 pada desktop 1280×900 dan Pixel 7 emulasi 412×839: profil sama persisten, profil terpisah tidak memperoleh fixture, request/console/pageerror tidak mengandung fixture pada alur yang dijalankan, pembatalan penghapusan mempertahankan data, persetujuan menghapusnya, kontak resmi tetap tersedia. Assertion tambahan menempatkan pesan selesai di atas tombol ukuran teks. Ini tidak membuktikan semua kemungkinan kebocoran bebas risiko atau mikrofon/telepon fisik bekerja.

Isolasi browser memakai BrowserContext Playwright terpisah pada origin yang sama, bukan konfigurasi akun Chrome OS nyata. Kasus mobile memakai swipe CDP Chromium untuk scroll Menu; pengukuran posisi memakai kotak semantik Flutter, bukan span aksesibilitas yang memiliki transformasi skala. Assertion visibilitas, data tersimpan/terhapus dan jarak dari tombol ukuran teks tetap dijalankan.

Iterasi pertama berhenti pada tiga lint mobile (kurung kurawal). Iterasi browser menemukan margin scroll buatan pada helper dan status hasil yang perlu digulir; helper diperbaiki mengikuti viewport sebenarnya tanpa menghapus assertion penyimpanan/penghapusan. Pemeriksaan screenshot juga menemukan tombol ukuran teks menutupi ujung Menu: batas Menu kini menyisakan ukuran/posisi kontrol aksesibilitas. Log awal dipertahankan terpisah dari hasil akhir.

Pengujian fisik autentikasi, enkripsi hasil penulisan, backup/restore, screenshot/recents, STT/TTS, dan panggilan belum dilakukan. iOS belum dibangun; GitHub Actions tidak dijalankan pada tahap ini. Semua telepon otomatis dimock. Tidak mengubah backend/database atau menghapus kontak produksi.

Pengembangan memakai panel Suara dan halaman kontak lama. Tidak ada panggilan nyata pada audit maupun implementasi. Semua tindakan telepon pada automated testing menggunakan mock/intersepsi `tel:`. Tidak ada perubahan database produksi.

Hasil per test dari putaran akhir tersedia pada [TEST_RESULTS.md](TEST_RESULTS.md). Kontrak dan batasan implementasi ada pada [dokumentasi Suara](../voice/README.md).

## Checkpoint hasil runner ACTION_CALL (historis)

| Pemeriksaan | Lulus | Gagal | SKIP |
| --- | ---: | ---: | ---: |
| API (SQLite :memory:) | 141 | 0 | 0 |
| Paket bersama | 175 | 0 | 0 |
| Web | 137 | 0 | 9 |
| Mobile | 82 | 0 | 1 |
| Browser Chromium desktop + Pixel 7 emulasi | 24 | 0 | 0 |

Putaran bersih tahap ACTION_CALL selesai 4 Desember 2026 sekitar 18.00 WIB: **569 kasus unik, 559 PASS, 0 FAIL, 10 SKIP**. Tambahan 38 kasus dibanding checkpoint 521 PASS semuanya berada di paket bersama. Log lengkap: qa-results/direct-call-complete.log; XML/JSON/JSONL utama dan HTML Playwright dihasilkan ulang. Pengulangan tes terfokus tidak dihitung sebagai kasus tambahan.

Ketiga analyzer bersih pada putaran final; build web release JavaScript berhasil. Kompilasi Kotlin native final berhasil, dengan warning kompatibilitas API lama/Gradle yang dicatat di BUILD_WARNINGS. Semua tindakan telepon dimock. Screenshot web hasil putaran final voice-desktop.png (1280×900) dan voice-mobile.png (Pixel 7 emulasi) telah diperiksa; pada state hasil dialer yang terlihat tidak ditemukan tumpang tindih teks. Ini bukan pemeriksaan visual aplikasi Android fisik.

Pemeriksaan ulang empat skenario suara/kontak pada build dengan koreksi kontras terakhir juga lulus (qa-results/voice-focused.log); ini pengulangan empat kasus yang sama, bukan empat test case unik tambahan. HTML/JSON regresi penuh tetap memuat 24 kasus.

Catatan empat pengulangan tersebut merupakan riwayat checkpoint. Tahap ACTION_CALL menambah tes direct dan menjalankan regresi kembali; hasil terakhir selalu memakai artifact runner pada TEST_RESULTS.md.

Ketiga `flutter analyze --no-pub` selesai tanpa temuan. Sepuluh SKIP merupakan kasus peta lama dengan alasan yang sudah terdokumentasi; tidak ada SKIP suara baru. Build JavaScript final berhasil. Kotlin debug dialer/picker Android berhasil dikompilasi offline. iOS belum dibangun.

## Bukti dan cakupan

Tahap direct call menambah `direct_voice_call_test.dart` (28 kasus adapter/pengaturan) dan 10 kasus pada `voice_contact_flow_test.dart`, tanpa menghapus tes lama. Default dialer, aktif/nonaktif dan persist, izin granted/denied/permanentlyDenied, unsupported, kategori/nomor resmi termasuk bentuk 0/+62/00, nomor invalid, mode prompt tidak dipromosikan, pencabutan izin, missing adapter, fallback aman, exception/timeout tidak pasti, keyboard/refresh, dan ukuran 390px/teks 200% diuji. Tes alur direct menguji suara/tombol, partial, callback lama, double tap, negasi, batal, expiry, close, session end, kategori berubah, nama ambigu dan cancel audio gagal.

MethodChannel merupakan mock: tes ini memvalidasi keputusan Dart atas status/hasil native, bukan menekan dialog izin Android atau membuktikan catch Kotlin dijalankan perangkat. Native ACTION_CALL/CALL_PHONE/emergency/capability guard diverifikasi melalui pembacaan source dan kompilasi, belum instrumentasi Android. Native hasil `submitted` hanya berarti startActivity diterima; tidak dianggap koneksi telepon berhasil. `safeFallback` membuka dialer, sedangkan exception tak dikenal/timeout tidak mengulang atau membuka dialer otomatis.

Regresi mobile awal menemukan tiga kegagalan fixture karena callStatus belum dimock dan timer tersisa. Fixture diperbaiki pada test_helpers dan lima file tes shell; assertion lama tetap. Reporter juga diperbaiki agar warning CRLF Git tidak memutus PowerShell. Hasil akhir menggunakan putaran sesudah perbaikan, bukan mengubah kegagalan awal menjadi PASS secara manual.

- `voice_intent_test.dart`: navigasi lama, frasa spesifik, koreksi, negasi, sinonim, query nama/alias, back, unknown, konfirmasi.
- `phone_number_test.dart`: nomor pendek/panjang/+62/internasional, karakter berbahaya, dan channel mock.
- `contact_repository_test.dart`: CRUD pribadi/daerah, alias, nama sama, favorit, restart penyimpanan tanpa jaringan, namespace owner, write failure, data rusak, dan penanda verifikasi palsu.
- `voice_contact_flow_test.dart`: final/partial, konfirmasi suara/manual, waktu habis, tutup panel, callback lama, perubahan nomor, kontak ambigu/tidak ada, confidence rendah, penolakan izin, timeout cancel/stop/TTS, error dialer, teks 200% pada 320px.
- `device_contact_picker_test.dart`: adapter Android/iOS dengan channel palsu, pembatalan dan platform tanpa picker. Ini tidak mengeksekusi UIKit/ContactsUI.
- `contact_management_test.dart`: validasi form, tambah/edit/hapus, alias, favorit, kontak perangkat dengan channel mock, dialog error dan salin nomor, form pada 390px/teks 200%.
- `tests/e2e/voice-contacts.spec.js`: kontak tersimpan saat jaringan offline, persist setelah pemuatan ulang, pencarian alias, tidak mengunggah isi kontak, serta jalur SDK web dengan Web Speech palsu sampai URI telepon yang dicegat. Desktop 1280×900 dan Pixel 7 emulasi browser.

Tes lama dipertahankan. Assertion kontak web diperbarui untuk daftar nasional+daerah dan konfirmasi sebelum membuka telepon. Tes mobile tidak lagi menunggu animasi mikrofon berulang selesai sebelum mengirim transkrip palsu.

Kompilasi `:app:compileDebugKotlin --offline` berhasil untuk jalur dialer/picker Android. Ini bukan pengujian HP atau keberhasilan dialer nyata. Build web release JavaScript berhasil; Wasm dry-run masih memperingatkan interop upstream flutter_tts. Font Cupertino disertakan dan di-tree-shake, tidak ada klaim ikon iOS fisik.

Kontras komponen tambahan dihitung dengan `contrast-check.py`: putih/#163F60 = 10,97:1; #8DE5EC/#0C2B45 = 10,06:1; #D1D9E2/#163F60 = 7,70:1. Ini memvalidasi pasangan warna tersebut, bukan sertifikasi seluruh aplikasi memenuhi WCAG.

## Penilaian checkpoint sebelum ACTION_CALL

Skor 0–100 berikut dipertahankan sebagai penilaian checkpoint `7fd7978`, sebelum penambahan ACTION_CALL. Skor mengevaluasi kelengkapan kode dan bukti tes, bukan persentase akurasi suara. 100 memerlukan validasi platform nyata yang belum tersedia. Tidak menaikkan skor panggilan nyata berdasarkan mock.

| Aspek | Audit sebelumnya | Setelah implementasi | Batas bukti |
| --- | ---: | ---: | --- |
| Integrasi STT | 80 | 85 | Locale/status/confidence; browser memakai layanan palsu |
| Integrasi TTS | 75 | 80 | Timeout dan urutan capture; pelafalan belum diuji |
| Pemrosesan perintah | 65 | 85 | Intent bertipe dan regresi teks; berbasis aturan |
| Variasi Indonesia | 45 | 75 | Sinonim/koreksi/negasi teruji; bukan bahasa bebas |
| Navigasi langsung | 80 | 85 | Tujuan lama dan back; fisik belum diuji |
| Kontak darurat melalui suara | 30 | 80 | Repository dan target eksplisit; data nomor tidak diverifikasi ulang |
| Pencarian kontak melalui suara | 0 | 85 | Nama/alias/ambiguitas teruji dengan transkrip palsu |
| Panggilan melalui suara | 0 | 80 | Meminta dialer setelah konfirmasi; bukan panggilan tersambung |
| Konfirmasi/pembatalan suara | 0 | 85 | Target-bound, 30 detik, sekali konsumsi |
| Offline suara | 30 | 40 | Kontak/parser lokal; STT/TTS offline belum terverifikasi |
| Kesetaraan web/mobile | 65 | 80 | Domain bersama; picker iOS tersedia di source, belum dibangun/diuji |
| Keamanan/privasi | 75 | 80 | Tidak ada upload; storage lokal tidak terenkripsi |
| Aksesibilitas/tooltip | 75 | 80 | Reflow, reduced motion, semantics; TalkBack/VoiceOver belum diuji |
| Validasi | 50 | 85 | Nomor, form dan trust metadata; bukan verifikasi nomor aktif |
| Error handling | 70 | 85 | Batas tunggu audio dan fallback; handler OS nyata belum diuji |
| Kualitas source | 75 | 80 | Model/repository/adapter bersama; DTO bawaan kedua app masih terpisah |
| Automated testing | 70 | 85 | Unit/widget/regresi/browser mock; tanpa korpus audio/perangkat fisik |

| Pengembangan | Kesiapan saat audit | Implementasi sekarang |
| --- | ---: | ---: |
| Kontak pribadi | 25 | 85 |
| Tambahan bantuan daerah | 35 | 85 |
| Alias/nama panggilan | 20 | 85 |
| Pencarian kontak suara | 25 | 85 |
| Pembukaan dialer suara | 30 | 80 |
| Konfirmasi/pembatalan suara | 20 | 85 |

Angka tersebut mengevaluasi fondasi/implementasi teruji dengan mock, tidak menilai koneksi telepon aktual.

## Belum terverifikasi

STT/TTS Indonesia nyata; offline recognition/voice pack; noise/dialek; latensi median/p95; WER/CER; Android contact picker dan dialer pada HP; iOS build/picker/dialer nyata; pembaca layar perangkat; GitHub Actions remote; keberadaan/keaktifan nomor resmi. Tidak melakukan panggilan sungguhan untuk menguji nomor darurat.

Untuk benchmark berikutnya gunakan audio berizin dengan transkrip dan intent/target rujukan. Pisahkan WER/CER, keberhasilan intent, pemilihan kontak, salah tujuan, median/p95 tiap tahap, serta keberhasilan konfirmasi/pembatalan. Intersepsi dialer wajib tetap aktif; jangan memakai nomor darurat untuk panggilan uji.

## Delivery Gate Anti-Slop, perubahan Suara dan privasi

Audit privasi memakai dials yang sama dan mempertahankan seluruh gate per aturan di bawah. Bukti tambahan: penghapusan dengan konfirmasi pada 390px/200%/reduced motion, pembatasan kontak terkunci pada daftar/editor/suara, tooltip eksplisit, Menu yang dapat di-scroll, serta kotak pesan yang berada di atas tombol ukuran teks pada browser. Warna dan font memakai token RANAH yang sama; tidak ada aset/halaman/navbar baru. Screenshot privacy-desktop.png dan privacy-mobile.png diperiksa langsung pada state hasil penghapusan; pesan terlihat dan tidak tertutup tombol ukuran teks. Tidak menilai dialog kredensial OS, TalkBack/VoiceOver fisik atau keamanan perangkat sebagai PASS berdasarkan widget fake.

Lingkup penilaian adalah perubahan UI/source tahap ini, berdasarkan widget test, source dan build. Tidak menyatakan UI izin/telepon fisik atau seluruh aplikasi tersertifikasi aksesibel. Arah mengikuti permintaan mempertahankan RANAH: latar gradien lama, tipografi aplikasi, aksen cyan dan panel Suara lama. ENERGY 2, RHYTHM 2, MOTION 1 untuk penambahan pengaturan: kontrol jelas, jarak memisahkan pengaturan dari layanan, gerakan hanya indikator proses yang mengikuti reduced motion.

| Hard gate | Status dan bukti |
| --- | --- |
| R-02 | PASS: teks UI baru tidak memakai em dash. |
| R-03 | PASS: pengaturan 390px/teks 200% dan panel 320px/200% tanpa exception overflow pada widget test. |
| R-17 | PASS: angka tes berasal dari runner; tidak menambah statistik pemasaran. |
| R-18 | PASS: tidak menambah testimonial. |
| R-23 | PASS: tidak membuat aset atau navbar baru; penempatan pengaturan memakai Menu lama. |
| R-24 | PASS: tidak menambah tautan navbar/rute. |
| R-25 | PASS: putih/#164555 10,41:1; D1D9E2 7,31:1; 8DE5EC 7,22:1; FFBAC2 6,47:1 pada endpoint gradien paling terang, dihitung dengan contrast-check.py. |
| R-26 | PASS: toggle, refresh dan konfirmasi memiliki handler; fungsi diuji dengan mock. |
| R-27 | PASS: loading, permission denied, unsupported, error dan status tidak pasti ada di source; kasus utama memiliki assertion. |
| R-28 | PASS: tidak menambah FAQ. |
| R-32 | PASS: Tab/Space mengaktifkan toggle dalam widget test; kontrol Material mempertahankan fokus bawaan. |
| R-33 | PASS: implementasi ada pada Dart/Kotlin source; tidak memakai injeksi patch runtime. |
| R-34 | PASS: tidak menambah atau mengubah theme toggle. |
| R-35 | PASS: build JavaScript dan kompilasi Kotlin berhasil; widget test menekan toggle, refresh dan konfirmasi serta membatalkan lewat perintah. Dialog Android nyata belum diuji. |
| R-36 | PASS: pesan tidak mengklaim tersambung; timeout tidak dianggap sukses. |
| R-37 | PASS: arah mempertahankan desain/arsitektur berasal dari instruksi pengguna dan komponen lama. |
| R-38 | PASS: tidak menambah kontak produksi/fakta layanan buatan; fixture telepon tetap dimock. |
| R-39 | PASS: SwitchListTile/tombol Material bernama jelas, tooltip/status live region, busy disabled dan reduced-motion assertion. Pembaca layar fisik belum diuji. |
| R-40 | PASS: tidak menambah media/third-party script atau klaim performa. |

| Purpose gate | Status dan alasan |
| --- | --- |
| R-01 | PASS: gradien hanya latar aplikasi yang sudah ada; tidak menambah glow. |
| R-04 | PASS: ikon refresh menunjukkan pemeriksaan ulang izin; tidak memakai ikon dekoratif baru. |
| R-06 | PASS: mengikuti font tema; tanpa monospace/uppercase dekoratif baru. |
| R-07 | PASS: tidak menambah grid latar. |
| R-08 | PASS: tidak menambah panah dekoratif pada tombol. |
| R-09 | PASS: tidak menambah badge/pill dekoratif. |
| R-10 | PASS: tidak menambah blur/glass. |
| R-12 | PASS: tidak menambah bayangan. |
| R-13 | PASS: tidak menambah glow. |
| R-14 | PASS: tidak menambah kumpulan kartu fitur; pengaturan satu bagian pada Menu. |
| R-19 | PASS: progress hanya menandai proses; reduced motion menggantinya dengan status teks. |
| R-22 | PASS: tidak menambah ilustrasi. |

| Liveliness | Status dan bukti |
| --- | --- |
| Dials | PASS: ENERGY 2/RHYTHM 2/MOTION 1 didefinisikan untuk perubahan ini. |
| Konsistensi | PASS: toggle dan status mempertahankan komposisi konten sederhana; tidak menambah animasi dekoratif. |
| Fokus | PASS: label panggilan langsung dan target/nomor menjadi fokus pada masing-masing state. |
| Ruang | PASS: jarak 24 setelah kartu Menu memisahkan pengaturan; jarak status mengelompokkan penjelasan. |
| Aksen | PASS: cyan dipakai pada toggle/tindakan; teks utama putih. |
| Identitas | PASS: latar, tema dan pola panel Suara RANAH lama dipertahankan. |
| Design Read | PASS: user meminta tampilan lama dipertahankan; AppBackground/AppTheme/Menu/panel dibaca sebelum penambahan. |

| Craftsmanship/quality | Status dan bukti |
| --- | --- |
| C-1 | PASS: tiap penambahan menjelaskan izin, mode atau hasil aktual. |
| C-2 | PASS: handler nyata diuji; native panggilan tetap memerlukan validasi fisik. |
| C-3 | PASS: bagian pengaturan diperlukan untuk opt-in yang diminta. |
| C-4 | PASS: state loading/denied/unsupported/reduced-motion/teks besar/keyboard diuji pada widget. |
| C-5 | PASS: batas mock, kompilasi dan perangkat fisik dipisahkan pada laporan. |
| R-05 | PASS: tidak menambah template halaman/landing page. |
| R-11 | PASS: radius kartu/tombol lama tidak diubah. |
| R-15 | PASS: tindakan berbunyi Telepon sekarang, Buka dialer dan Periksa ulang izin. |
| R-16 | PASS: teks UI menjelaskan tindakan, tanpa buzzword pemasaran. |
| R-20 | PASS: menambah fungsi pada pola Menu/Suara RANAH yang ada; tidak mengganti identitas. |
| R-21 | PASS: memakai latar gelap aplikasi yang sudah ada sesuai instruksi, bukan theme baru. |
| R-29 | PASS: warna UI baru seluruhnya dari pasangan yang sudah dipakai RANAH. |
| R-30 | PASS: tidak mengadaptasi template produk lain. |
| R-31 | PASS: alasan tata letak, warna, ikon dan motion dicatat pada gate ini. |

Panduan perangkat nyata: [DEVICE_TESTING](../voice/DEVICE_TESTING.md). Seluruh DC-P01–DC-P20 belum dijalankan. UI Mode/headed tetap tersedia; tidak dibuka interaktif pada tahap ACTION_CALL ini.
