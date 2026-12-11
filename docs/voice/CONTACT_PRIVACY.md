# Privasi kontak lokal RANAH

Implementasi 4 Desember 2026. Dokumen ini membedakan pemeriksaan source, tes dengan fake, kompilasi, dan perilaku perangkat yang belum diuji. Tidak ada panggilan nyata, penghapusan kontak produksi, perubahan backend/SQL, login, atau sinkronisasi yang dilakukan.

Hasil akhir: **585 PASS, 0 FAIL, 10 SKIP dari 595 kasus**. Tiga analyzer bersih, release JavaScript dan kompilasi Kotlin berhasil. Seluruh 28 tes browser lulus pada putaran terakhir. Detail per kasus, batas bukti dan log: [VOICE_TEST_RESULTS](../qa/VOICE_TEST_RESULTS.md). Build iOS dan seluruh verifikasi perangkat fisik tetap belum dilakukan.

## Penyimpanan sebelum dan sesudah

| Platform | Sebelum | Sekarang |
| --- | --- | --- |
| Web | JSON SharedPreferences/localStorage pada origin dan profil browser | Tetap sama; informasi risiko dan penghapusan massal dengan konfirmasi ditambahkan. Tidak mengklaim enkripsi atau kunci browser. |
| Android | JSON SharedPreferences | Adapter native menulis AES-256-GCM dengan IV acak dan AAD namespace, key dibuat Android Keystore; ciphertext memakai AtomicFile dalam noBackupFilesDir. Implementasi source dan kompilasi diperiksa; hasil enkripsi pada perangkat fisik belum diverifikasi. |
| iOS | JSON SharedPreferences | Adapter Keychain, WhenUnlockedThisDeviceOnly; kebijakan kunci juga di Keychain. Source tersedia, belum dibangun atau dijalankan di iPhone. |

Namespace lama `ranah.contacts.v1.<owner-base64url>` dipertahankan. Native membaca penyimpanan aman terlebih dahulu; jika belum ada, menyalin byte JSON lama, membacanya kembali, dan hanya menghapus salinan SharedPreferences setelah cocok. Gagal menulis/membaca/verifikasi mempertahankan data lama. Migrasi tidak diam-diam kembali memakai plaintext bila adapter gagal. Data aman yang sudah tersedia tidak ditimpa salinan lama ketika pembersihan sebelumnya terputus. Payload rusak tidak otomatis dihapus atau diganti.

Pemuatan kontak juga diuji ketika aplikasi masuk latar di tengah pembacaan: sesi tanpa perlindungan tetap menyelesaikan pembacaan sebelum mutasi, sedangkan pemuatan yang dibatalkan sebelum status privasi diketahui dapat dicoba ulang. Ini mencegah cache future lama membuat daftar kosong yang kemudian menimpa kontak tersimpan.

Tanpa akun, isolasi berarti sandbox instalasi aplikasi atau profil browser/origin, bukan orang yang bergantian memakai perangkat sama. Tab dan jendela pada profil sama berbagi kontak. Owner namespace bukan autentikasi. Tidak ada endpoint, MySQL, atau analitik kontak yang ditambahkan. Form pengaduan merupakan alur lain yang dapat mengirim data ketika pengguna mengirim pengaduan; klaim privasi ini khusus repository kontak tambahan. STT dapat mengirim audio/transkrip ke penyedia OS/browser; RANAH tidak menjamin STT offline.

## Pengaturan dan penguncian

Bagian **Pengaturan Suara dan Privasi** memakai Menu lama; halaman Kontak Darurat memiliki pintasan ke Menu. Toggle panggilan langsung tetap tersedia di mobile. Web menjelaskan batas browser. Penghapusan massal menghapus kontak tambahan pribadi/daerah serta favoritnya setelah konfirmasi; kontak resmi tetap tersedia. Tidak menghapus backup historis, clipboard, atau data yang sudah dibagikan ke aplikasi Telepon.

Menu web memakai scroll dengan tinggi dibatasi viewport. Batas bawah menyisakan ukuran 48dp dan posisi tombol ukuran teks yang sudah ada, inset aman dan jarak tema, sehingga pesan privasi tidak tertutup kontrol aksesibilitas. Tidak mengubah tinggi halaman lain, menghilangkan widget, atau menggunakan clipping untuk menyembunyikan overflow. Tes browser memeriksa pesan selesai berada di atas tombol ukuran teks.

Perlindungan tambahan native default nonaktif. Mengaktifkan/menonaktifkan memerlukan autentikasi OS; RANAH tidak membuat, menyimpan, atau mencatat PIN. Android menggunakan dialog PIN/pola/sandi perangkat. iOS meminta deviceOwnerAuthentication yang dapat menawarkan biometrik atau kode perangkat. Dukungan nyata bergantung konfigurasi perangkat dan belum diuji fisik.

Saat aktif, autentikasi memberikan sesi dua menit; latar aplikasi dan tombol kunci mengakhirinya. Cache kontak/alias/favorit dan kueri pencarian dibersihkan saat terkunci. Dialog editor/telepon ditutup atau disembunyikan. Daftar, pencarian, suara, dan konfirmasi panggilan memeriksa pembatasan; callback lama diperiksa kembali. Panggilan langsung Android juga memeriksa kunci native. Hasil native `locked` tidak memicu fallback. Kontak resmi tetap dapat dicari/dipanggil melalui dialer. Hasil pencarian kosong saat terkunci meminta membuka perlindungan tanpa menampilkan nama/nomor tersimpan.

ACTION_DIAL tetap default. ACTION_CALL tetap opt-in Android khusus kontak pribadi yang memenuhi aturan. Snapshot target, konfirmasi 30 detik, pembatalan, sekali konsumsi, deduplikasi native dan penanganan hasil tidak pasti dipertahankan. Kunci tidak dapat membatalkan tindakan yang sudah diserahkan ke aplikasi Telepon.

## Batas keamanan dan risiko sisa

- Enkripsi Android menggunakan algoritme platform, bukan kunci hardcoded. Key tidak dipasang sebagai auth-bound key: kredensial OS mengendalikan gerbang akses native/aplikasi. Jangan menyebut ini jaminan bahwa setiap dekripsi dipaksa autentikasi hardware. Hardware backing/StrongBox tidak diperiksa.
- Orang yang mengetahui kunci layar tetap dapat membuka perlindungan. Root/jailbreak, proses aplikasi yang dikompromikan, debugging/instrumentasi berwenang, dan memori saat terbuka berada di luar jaminan ini.
- Android mengecualikan SharedPreferences Flutter, kebijakan kontak, dan preferensi direct-call dari backup/transfer lewat XML; ciphertext berada di noBackupFilesDir. Efektivitas aturan pada versi Android/OEM dan backup lama belum diuji. Backup lama tidak bisa ditarik kembali oleh perubahan ini.
- Android memasang FLAG_SECURE ketika perlindungan aktif pada seluruh Activity. Perilaku screenshot/recents/recording perlu diuji fisik. iOS belum mempunyai penutup app-switcher; screenshot/recents tidak dijamin terlindungi.
- Keychain ThisDeviceOnly mencegah migrasi item ke perangkat lain menurut kontrak platform, tetapi dapat bertahan setelah uninstall pada perangkat sama. Kebijakan perlindungan disimpan bersama untuk menghindari reset toggle membuka data lama. Perilaku reinstall nyata belum diuji.
- Web tetap rentan terhadap pembaca DevTools, ekstensi berizin dan XSS origin yang sama. Kunci UI tanpa model kunci terpisah tidak mengamankan localStorage, sehingga tidak ditambahkan klaim perlindungan semu.
- Penghapusan adalah penghapusan logis payload kontak tambahan, bukan jaminan secure erase media/backup. Kehilangan key/data aplikasi dapat membuat kontak tidak dapat dipulihkan; tidak ada server pemulihan.
- Error adapter/repository bersifat umum tanpa payload/nama/nomor; tes mengamati jalur log/request yang dijalankan, bukan pembuktian bebas kebocoran pada seluruh OS atau layanan STT.
- Pemeriksaan dependency Android lokal: speech_to_text 7.5.0 mengatur debugLogging default false, dan aplikasi tidak mengaktifkannya. Log status utterance flutter_tts 4.2.5 memakai UUID acak. Plugin masih memiliki log error/konfigurasi; log penyedia OS dan kondisi error perangkat tetap harus diperiksa fisik. Tidak memodifikasi Pub cache atau mengklaim semua log sistem bebas data sensitif.
- Adapter web flutter_tts upstream memiliki `print(event)` pada callback error. SDK Dart mengonversi objek menjadi string sebelum console.log; tidak ditemukan logging teks ujaran eksplisit pada baris tersebut. Skenario error TTS engine browser nyata belum diverifikasi dan tetap masuk audit lanjutan. Tes request/log fixture pada alur CRUD bukan bukti bahwa semua jalur error dependency telah diuji.

## Lokasi implementasi

| Bagian | File/fungsi utama |
| --- | --- |
| Adapter/migrasi | packages/ranah_accessibility/lib/src/contact_storage.dart: NativeContactStorage.read/write |
| Kebijakan/cache | contact_repository.dart: load, unlock, setProtection, lock, deleteAllAdditional |
| Pengaturan/dialog | contact_privacy_settings.dart: ContactPrivacySettings, ContactAccessGuard |
| Daftar/editor/pencarian | contact_management.dart: ContactManagement |
| Telepon/suara | phone_actions.dart, direct_voice_call.dart, voice_navigation_sheet.dart |
| Android | ContactVault.kt, MainActivity.kt, AndroidManifest.xml, res/xml/contact_*rules.xml |
| iOS | ios/Runner/AppDelegate.swift: ContactVault; Info.plist |
| Integrasi Menu/lifecycle | ranah_mobile/lib/app/main_shell.dart, pages/menu_page.dart; ranah_web/lib/app/ranah_app.dart |
| Pengujian | contact_privacy_test.dart; tests/e2e/contact-privacy.spec.js; suite suara/telepon yang sudah ada |
| Ekspor/pengaturan bersama | packages/ranah_accessibility/lib/ranah_accessibility.dart; lib/src/direct_call_settings.dart |
| Pintasan halaman kontak | ranah_mobile/lib/pages/contact_complaint_page.dart; ranah_web/lib/pages/emergency_contacts_page.dart |
| Pemilihan storage web | ranah_web/lib/data/emergency_contacts.dart |
| Fixture native mobile | ranah_mobile/test/test_helpers.dart; main_shell_test.dart, contact_complaint_page_test.dart, mitigation_page_test.dart, news_integration_test.dart, voice_navigation_test.dart |
| Dokumentasi | docs/voice/README.md, IMPLEMENTATION_REPORT.md, DEVICE_TESTING.md, CONTACT_PRIVACY.md; docs/qa/TEST_PLAN.md, TEST_CASES.md, TEST_RESULTS.md, VOICE_TEST_RESULTS.md, RUNNING_TESTS.md, BUILD_WARNINGS.md, ANDROID_MANUAL_CHECKLIST.md, VALIDATION_RULES.md, TOOLTIPS.md |

Tidak menambah dependency. Keystore/Keychain dan autentikasi dipanggil melalui MethodChannel. Hasil runner terbaru: [TEST_RESULTS](../qa/TEST_RESULTS.md), batas pengujian: [VOICE_TEST_RESULTS](../qa/VOICE_TEST_RESULTS.md).

## Pemeriksaan perangkat fisik yang masih wajib

Semua berikut **belum dijalankan**. Pakai nomor fixture yang bukan nomor darurat; jangan melakukan panggilan darurat.

1. Instal versi lama berisi kontak uji; upgrade, verifikasi semua atribut/favorit, periksa plaintext hilang hanya setelah salinan aman terbaca. Simulasikan penyimpanan penuh/kegagalan dan pastikan data lama tidak ditimpa.
2. Periksa file ciphertext/Keystore pada Android uji dan Keychain pada iPhone uji menggunakan lingkungan yang diizinkan; pastikan tidak ada nama/nomor pada log aplikasi. Jangan memakai data kontak asli untuk debugging.
3. Aktifkan perlindungan; batalkan/salahkan kredensial, buka dengan benar, kunci manual, tunggu dua menit, pindah aplikasi, kunci layar, lalu kembali. Ulangi saat editor, pemilih nomor, dan konfirmasi suara masih terbuka.
4. Saat terkunci coba alias/nama/nomor, favorit, salin, dialer, dan perintah suara kontak pribadi. Pastikan tidak ada target tersimpan atau tindakan telepon. Uji kontak resmi tetap tersedia tanpa autentikasi kontak tambahan.
5. Cek Android tanpa kunci layar, perubahan PIN, pencabutan izin telepon, rotasi, restart, app-switcher, screenshot/recording, TalkBack dan teks besar. Cek perilaku autentikasi iOS dan VoiceOver di perangkat yang mendukung.
6. Backup/restore dan transfer pada perangkat/versi OS yang ditargetkan: data tambahan tidak ikut berpindah melalui aturan Android; uji kehilangan key dan reinstall. Jangan menyimpulkan dari XML atau fake saja.
7. Web: profil sama tetap berbagi, profil baru terpisah, reload persisten, hapus data browser hilang, konfirmasi hapus dan pembatalan benar. Audit CSP/dependency/XSS deployment terpisah sebelum mengklaim keamanan origin.
8. Verifikasi alur ACTION_DIAL/CALL dengan nomor uji milik penguji dan izin eksplisit di luar automated testing. Keberhasilan startActivity bukan bukti panggilan tersambung.

Rujukan platform: [Android Keystore](https://developer.android.com/privacy-and-security/keystore), [KeyguardManager](https://developer.android.com/reference/android/app/KeyguardManager), [Apple deviceOwnerAuthentication](https://developer.apple.com/documentation/localauthentication/lapolicy/deviceownerauthentication), [Keychain ThisDeviceOnly](https://developer.apple.com/documentation/security/ksecattraccessiblewhenunlockedthisdeviceonly).
