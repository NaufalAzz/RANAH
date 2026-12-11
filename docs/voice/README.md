# Suara dan kontak RANAH

Perbaikan STT Android 6 Desember 2026: [penyebab, locale, diagnostik dan hasil perangkat](ANDROID_STT_FIX.md). Daftar bahasa bukan bukti tunggal dukungan pengenalan; aplikasi mencoba permintaan Indonesia secara eksplisit dan membedakan error aktual layanan.

Implementasi 4 Desember 2026 memperluas panel **Suara** yang sudah tersedia. Navbar tidak ditambah menu baru. Engine tetap `speech_to_text` 7.5.0 dan `flutter_tts` 4.2.5; pemrosesan intent dan pencarian kontak berjalan lokal, tanpa API AI berbayar.

## Perintah

| Intent | Contoh | Perilaku |
| --- | --- | --- |
| NAVIGATE | buka beranda / panduan / peta / berita / notifikasi / menu | Membuka tujuan lama |
| NAVIGATE | aktivitas gunung, status gunung api, berita gunung api | Frasa spesifik diprioritaskan |
| GO_BACK | kembali, mundur | Menutup panel dan kembali lewat navigasi aplikasi |
| SHOW_CONTACTS | kontak darurat, buka menu kontak | Membuka halaman Kontak Darurat yang ada |
| FIND_CONTACT | cari kontak ibu, cari nomor mama, cari mama | Mencari nama atau alias, tanpa menyiapkan panggilan |
| CALL_CONTACT | telepon ibu, hubungi mama, telfon bunda | Mencari kontak, menampilkan nomor, meminta konfirmasi |
| CALL_EMERGENCY | telepon polisi, panggil BPBD, telepon darurat | Mencari kontak bantuan non-pribadi, tetap meminta konfirmasi |
| CONFIRM_CALL | ya, iya, ya telepon, ya telepon sekarang, konfirmasi, lanjutkan panggilan | Hanya berlaku untuk tujuan aktif yang belum kedaluwarsa |
| CANCEL_CALL | batal, batalkan peta, jangan telepon ibu, hentikan, stop | Menghapus permintaan tertunda dan menghentikan sesi |
| UNKNOWN | ucapan tanpa intent yang sesuai | Pesan coba lagi; tidak membuka dialer |

Sinonim panggilan yang dinormalisasi: `telfon`, `telpon`, `menelepon`, `menelpon`, `nelpon`, `hubungi`, `panggil`. Nama/alias tidak ditebak menggunakan fuzzy matching. Hasil confidence positif di bawah 0,5 pada permintaan kontak meminta pengulangan; nilai nol/tidak tersedia tidak dianggap sebagai pengukuran confidence. Ambang ini merupakan kebijakan konservatif awal, belum dikalibrasi melalui korpus audio.

Koreksi `bukan peta, buka berita` dan `tidak perlu berita, buka peta` mengambil tindakan eksplisit terakhir pada klausa koreksi. `batalkan peta` membatalkan, bukan membuka Peta. Pemrosesan ini berbasis aturan, bukan pemahaman bahasa umum. Kalimat kompleks di luar pola yang didokumentasikan dapat meminta pengulangan.

### Kata kunci navigasi lama

| Tujuan | Kata kunci |
| --- | --- |
| Beranda | beranda, awal, home |
| Panduan | panduan, mitigasi, petunjuk, keselamatan, erupsi, gunung, api, evakuasi |
| Peta | peta, lokasi, zona, kawasan, rawan, gunung, api, evakuasi, jalur, rute |
| Aktivitas | gunung, api, aktivitas, status, laporan, informasi, info, vulkanik |
| Berita | berita, informasi, info, artikel, gunung, api, erupsi |
| Kontak | kontak, darurat, telepon, nomor, petugas, bantuan, pengaduan |
| Notifikasi | notifikasi, pemberitahuan, peringatan |
| Menu | menu, layanan |

Kata bersama seperti `gunung` tetap dapat menghasilkan beberapa pilihan. Frasa spesifik di atas mengatasi kasus `aktivitas gunung`. Parser kompatibilitas `resolveVoiceCommand` tetap mengembalikan tujuan navigasi; panel menggunakan `resolveVoiceIntent` untuk menjalankan intent bertipe.

## Arsitektur dan batas tindakan

`DeviceVoiceEngine → transkrip final → resolveVoiceIntent → ContactRepository → VoiceCallRequest → DirectVoiceCall / openPhoneDialer`.

- `packages/ranah_accessibility/lib/src/voice_command.dart`: intent, normalisasi dan parser kompatibilitas.
- `voice_engine.dart`: SDK STT/TTS, locale, status capture, confidence dan level suara opsional.
- `voice_navigation_sheet.dart`: panel lama, state proses, pencarian, pilihan dan konfirmasi.
- `voice_call_request.dart`: snapshot identitas/nama/nomor, kedaluwarsa, sekali konsumsi.
- `contact_repository.dart`: model bersama, CRUD, pencarian nama/alias, favorit, penyimpanan.
- `contact_management.dart`: kontrol pengelolaan yang ditanam pada halaman Kontak Darurat lama.
- `phone_number.dart`, `phone_actions.dart`: aturan nomor, adapter dialer, konfirmasi manual dan fallback salin.
- `direct_voice_call.dart`: status/pengaturan Android dan pemilihan jalur telepon setelah konfirmasi; `direct_call_settings.dart`: toggle di halaman Menu mobile.
- Data kontak bawaan dan metadata sumber tetap berasal dari masing-masing aplikasi.

Hanya hasil final yang dapat membuat permintaan panggilan. Tujuan, nomor dan mode ditampilkan/dicoba dibacakan, lalu STT diaktifkan kembali untuk konfirmasi. Jika TTS tidak tersedia, teks dan tombol tetap tersedia. TTS dihentikan sebelum STT dimulai. Bila cancel/stop audio gagal saat konfirmasi, permintaan dibatalkan tanpa tindakan telepon; tombol tidak melewati pemeriksaan tersebut.

Permintaan berlaku 30 detik sejak tujuan ditampilkan. Nama dan nomor diperiksa kembali pada repository saat konfirmasi. Perubahan/penghapusan kontak, pembatalan, penutupan panel, lifecycle tertentu, atau waktu habis membatalkan permintaan. Request dikonsumsi sebelum pemanggilan adapter sehingga callback/retry lama tidak dapat mengirimnya dua kali. Pilihan nama sama atau kontak dengan beberapa nomor memerlukan pemilihan eksplisit.

`batal` menghentikan permintaan di RANAH; tidak dapat menutup panggilan yang sudah diserahkan kepada aplikasi Telepon. Pesan hasil menyatakan permintaan membuka dialer atau diserahkan kepada Android, bukan panggilan tersambung. Akhir sesi STT tanpa transkrip final membatalkan target; error STT yang teridentifikasi tetap menawarkan konfirmasi tombol hingga batas 30 detik.

## Kontak dan penyimpanan

Tiga kategori: Nasional, Bantuan daerah, Pribadi. Daftar nasional dan daerah ditampilkan bersama. Kontak bawaan tidak dapat diubah/dihapus lewat pengelolaan kontak. Tambahan pengguna dapat diedit/dihapus, memiliki beberapa nomor/alias, hubungan, wilayah, sumber, dan favorit; selalu tidak terverifikasi resmi.

Tidak ditemukan autentikasi akun pengguna umum pada alur publik web/mobile saat implementasi ini. Web memakai SharedPreferences/localStorage per origin dan profil browser; Android kini memakai adapter Keystore AES-GCM/no-backup dan iOS memakai adapter Keychain ThisDeviceOnly (belum dibangun di Windows), dengan key `ranah.contacts.v1.<owner-base64url>`. Owner bawaan adalah `local-device`. Repository menguji namespace pemilik terpisah untuk kesiapan akun mendatang; namespace ini **bukan autentikasi atau enkripsi**. Integrasi akun masa depan harus memasok owner dari identitas terautentikasi dan mengganti instance repository saat logout/pergantian akun.

Tidak ada endpoint kontak pribadi, migrasi SQL, atau unggahan kontak/audio yang ditambahkan. Web tidak mengenkripsi data; batas perlindungan native dan migrasi aman dijelaskan pada [CONTACT_PRIVACY](CONTACT_PRIVACY.md). Pengaturan Suara dan Privasi di Menu menyediakan kunci native opsional dan penghapusan kontak tambahan dengan konfirmasi. Data browser dapat hilang ketika storage dibersihkan; kontak web dan aplikasi mobile tidak tersinkron otomatis. Jangan menganggap profil browser bersama sebagai akun pribadi terisolasi.

Mutasi diserialkan dan diterapkan setelah penyimpanan berhasil. Kegagalan penulisan mempertahankan state lama. Data rusak tidak otomatis ditimpa. Kontak tersimpan tersedia tanpa jaringan setelah aplikasi dapat dijalankan; memuat aplikasi web dari awal secara offline tetap bergantung cache aset, bukan jaminan fitur ini.

Pemilih kontak Android memakai ACTION_PICK dan hanya mengambil kontak yang dipilih pengguna; penyimpanan tetap memerlukan tombol Simpan. Web memakai Contact Picker API jika tersedia pada browser. iOS menggunakan CNContactPickerViewController untuk memilih properti nomor; source adapter tersedia, tetapi build dan perilaku iPhone belum terverifikasi pada lingkungan Windows ini. Pemilihan hanya membagikan data yang dipilih, tanpa akses massal buku alamat: [kontrak Apple](https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller). Akses web membutuhkan konteks aman, browser yang mendukung, dan tindakan pengguna: [spesifikasi Contact Picker](https://www.w3.org/TR/contact-picker/). Tidak ada pembacaan massal buku alamat.

## Nomor dan platform telepon

Normalisasi hanya menghapus spasi, tanda kurung, titik, dan tanda hubung. Awalan `0`, `00`, atau `+` tidak dikonversi. Aturan sintaks bersama menerima 3–15 digit tanpa `+`, atau `+` diikuti digit pertama 1–9 dan total 8–15 digit. Ini menerima nomor layanan pendek, rumah, daerah, HP, +62, dan bentuk internasional; bukan validasi bahwa negara/operator/nomor tersebut benar-benar aktif. Bentuk `tel:`, ekstensi, huruf, `*`, `#`, `;`, serta karakter perintah ditolak. Kotlin menggunakan aturan yang sama.

| Platform | Tindakan | Batas |
| --- | --- | --- |
| Android standar | MethodChannel `ranah/phone_dialer`, ACTION_DIAL | Default; pengguna menekan panggil di aplikasi Telepon |
| Android langsung | ACTION_CALL, hanya setelah opt-in, izin dan konfirmasi | Khusus kontak pribadi yang memenuhi aturan; tidak mengetahui apakah tersambung |
| iOS | url_launcher, `tel:` | Bergantung perangkat dan keputusan iOS; belum diuji pada iPhone |
| Web | url_launcher web, `tel:` | Bergantung handler browser/OS dan batas tindakan pengguna |

Jika pembuka gagal, tampil dialog nomor yang dapat dipilih/disalin. Sebagian browser tidak melaporkan kegagalan handler eksternal secara andal. Jika konfirmasi suara tidak diizinkan membuka handler, gunakan tombol manual.

## Mengaktifkan panggilan langsung Android

Buka **Menu → Pengaturan Suara dan Privasi → Panggilan langsung melalui suara**. Halaman Pengaturan terpisah tidak ditemukan pada checkpoint `7fd7978`; toggle ditempatkan sebagai bagian pada halaman Menu/Layanan yang sudah tersedia. Tidak menambah navbar atau rute baru. Aktifkan toggle lalu berikan izin Telepon dari Android. Jika izin ditolak, toggle tetap nonaktif. Penolakan permanen menampilkan petunjuk Pengaturan Android; RANAH tidak mengulang dialog izin secara otomatis. Nonaktifkan toggle untuk kembali ke mode standar.

Preferensi disimpan native lokal melalui SharedPreferences `ranah.voice.calls`, key `enabled` (default false) dan `asked` untuk status permintaan izin. Tidak diunggah. Izin diminta saat opt-in, bukan saat startup atau saat konfirmasi panggilan; izin yang dicabut diperiksa kembali native sebelum tindakan. Ketersediaan radio, kemampuan panggilan suara dan handler diperiksa; pemeriksaan ini tidak membuktikan SIM, pulsa, sinyal atau koneksi tujuan.

ACTION_CALL membutuhkan CALL_PHONE dan tidak boleh dipakai untuk nomor darurat: [kontrak Android](https://developer.android.com/reference/android/content/Intent#ACTION_CALL). Perizinan mengikuti [alur runtime permission](https://developer.android.com/training/permissions/requesting). Native kembali memeriksa [nomor darurat Android](https://developer.android.com/reference/android/telephony/TelephonyManager#isEmergencyNumber(java.lang.String)); jika pemeriksaan gagal, panggilan langsung ditolak.

Aturan direct lebih ketat dari dialer: kategori Pribadi, bukan bawaan, 8–15 digit dengan `+` opsional, bukan deretan satu digit berulang, tidak sama dengan nomor resmi/bantuan yang dikenal repository. Perbandingan nomor resmi menyamakan bentuk Indonesia `0` dengan `+62` dan awalan internasional `00`; nomor tujuan yang dikirim tidak dikonversi. Sintaks bukan bukti nomor aktif atau bukan layanan berbayar. Nomor darurat/pendek, bantuan daerah dan kartu kontak manual selalu tetap menggunakan dialer. Nomor bantuan panjang yang belum tercatat tidak dapat diidentifikasi sempurna hanya dari digit; kategori kontak dan daftar bawaan tetap penting.

Mode dikunci ketika target ditampilkan. Mengaktifkan pengaturan sesudah prompt dialer tidak menaikkan tindakan menjadi ACTION_CALL. Menghapus izin/menonaktifkan fitur mengembalikan permintaan ke dialer. Konfirmasi terikat ID, nama, kategori, status bawaan dan nomor, dengan request ID unik; konsumsi sekali di Dart dan penolakan request ID berulang native mencegah pengiriman ganda.

Native mengembalikan `submitted` setelah startActivity diterima, `safeFallback` hanya pada penolakan sebelum dispatch (izin, kemampuan, nomor darurat, ActivityNotFound/SecurityException), atau `uncertain` bila status tidak dapat dipastikan. Hanya `safeFallback`/adapter belum terdaftar yang membuka ACTION_DIAL otomatis. Timeout 5 detik, respons tidak dikenal dan error native lain tidak membuka dialer atau mencoba ulang. Periksa aplikasi telepon sebelum membuat permintaan baru. Kegagalan membuka dialer tetap menyediakan salin nomor.

Web dan iOS tetap memakai `tel:`. Web tidak memasang pengaturan Android; pada Menu aplikasi iOS, kontrol dinonaktifkan dan menjelaskan bahwa fitur khusus Android. Dukungan ACTION_CALL tidak ditambahkan ke browser/iOS. Pengujian fisik: [DEVICE_TESTING.md](DEVICE_TESTING.md).

## Pengujian dan benchmark

Lihat [hasil QA suara](../qa/VOICE_TEST_RESULTS.md), [cara menjalankan](../qa/RUNNING_TESTS.md), dan [checklist Android](../qa/ANDROID_MANUAL_CHECKLIST.md).

Belum tersedia korpus audio Indonesia dengan transkrip rujukan dalam tugas ini. WER/CER, akurasi intent berbasis audio, akurasi pemilihan kontak akustik, salah tujuan, latensi median/p95 STT/TTS, dan keberhasilan konfirmasi pada perangkat nyata **belum diukur**. Tes parser teks dan mock browser tidak disebut benchmark audio.

STT meminta locale Indonesia; konfigurasi mendengarkan tetap 30 detik dengan pause 4 detik, bergantung batas OS. Tidak mengaktifkan `onDevice` secara paksa. Plugin 7.5.0 menyediakan opsi permintaan onDevice tetapi dukungan/paket bahasa perangkat belum diverifikasi. Tidak ada klaim STT offline. TTS Indonesia juga bergantung voice terpasang.

Level suara opsional dari engine memodulasi besar gelombang. Nilainya berbeda antarplatform dan bukan meter dB terkalibrasi. Tanpa callback level, gelombang hanya indikator status. Reduced motion menghentikan gerakan.
