# Suara dan kontak RANAH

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

`DeviceVoiceEngine → transkrip final → resolveVoiceIntent → ContactRepository → VoiceCallRequest → openPhoneDialer`.

- `packages/ranah_accessibility/lib/src/voice_command.dart`: intent, normalisasi dan parser kompatibilitas.
- `voice_engine.dart`: SDK STT/TTS, locale, status capture, confidence dan level suara opsional.
- `voice_navigation_sheet.dart`: panel lama, state proses, pencarian, pilihan dan konfirmasi.
- `voice_call_request.dart`: snapshot identitas/nama/nomor, kedaluwarsa, sekali konsumsi.
- `contact_repository.dart`: model bersama, CRUD, pencarian nama/alias, favorit, penyimpanan.
- `contact_management.dart`: kontrol pengelolaan yang ditanam pada halaman Kontak Darurat lama.
- `phone_number.dart`, `phone_actions.dart`: aturan nomor, adapter dialer, konfirmasi manual dan fallback salin.
- Data kontak bawaan dan metadata sumber tetap berasal dari masing-masing aplikasi.

Hanya hasil final yang dapat membuat permintaan panggilan. Satu hasil tidak langsung membuka dialer: tujuan/nomor ditampilkan dan dicoba dibacakan, lalu STT diaktifkan kembali untuk konfirmasi. Jika TTS tidak tersedia, teks dan tombol tetap tersedia. TTS dihentikan sebelum STT dimulai; kegagalan penghentian audio menyebabkan jalur suara berhenti dan menawarkan tombol manual.

Permintaan berlaku 30 detik sejak tujuan ditampilkan. Nama dan nomor diperiksa kembali pada repository saat konfirmasi. Perubahan/penghapusan kontak, pembatalan, penutupan panel, lifecycle tertentu, atau waktu habis membatalkan permintaan. Request dikonsumsi sebelum pemanggilan adapter sehingga callback/retry lama tidak dapat mengirimnya dua kali. Pilihan nama sama atau kontak dengan beberapa nomor memerlukan pemilihan eksplisit.

`batal` menghentikan permintaan di RANAH; tidak dapat menutup panggilan yang sudah berjalan di aplikasi Telepon. Pesan sukses hanya menyatakan permintaan membuka dialer, bukan panggilan tersambung.

## Kontak dan penyimpanan

Tiga kategori: Nasional, Bantuan daerah, Pribadi. Daftar nasional dan daerah ditampilkan bersama. Kontak bawaan tidak dapat diubah/dihapus lewat pengelolaan kontak. Tambahan pengguna dapat diedit/dihapus, memiliki beberapa nomor/alias, hubungan, wilayah, sumber, dan favorit; selalu tidak terverifikasi resmi.

Tidak ditemukan autentikasi akun pengguna umum pada alur publik web/mobile saat implementasi ini. Kontak tambahan disimpan memakai SharedPreferences per perangkat/origin browser, dengan key `ranah.contacts.v1.<owner-base64url>`. Owner bawaan adalah `local-device`. Repository menguji namespace pemilik terpisah untuk kesiapan akun mendatang; namespace ini **bukan autentikasi atau enkripsi**. Integrasi akun masa depan harus memasok owner dari identitas terautentikasi dan mengganti instance repository saat logout/pergantian akun.

Tidak ada endpoint kontak pribadi, migrasi SQL, atau unggahan kontak/audio yang ditambahkan. SharedPreferences tidak mengenkripsi data; perlindungan bergantung akun perangkat dan keamanan origin. Data browser dapat hilang ketika storage dibersihkan; kontak web dan aplikasi mobile tidak tersinkron otomatis. Jangan menganggap profil browser bersama sebagai akun pribadi terisolasi.

Mutasi diserialkan dan diterapkan setelah penyimpanan berhasil. Kegagalan penulisan mempertahankan state lama. Data rusak tidak otomatis ditimpa. Kontak tersimpan tersedia tanpa jaringan setelah aplikasi dapat dijalankan; memuat aplikasi web dari awal secara offline tetap bergantung cache aset, bukan jaminan fitur ini.

Pemilih kontak Android memakai ACTION_PICK dan hanya mengambil kontak yang dipilih pengguna; penyimpanan tetap memerlukan tombol Simpan. Web memakai Contact Picker API jika tersedia pada browser. iOS menggunakan CNContactPickerViewController untuk memilih properti nomor; source adapter tersedia, tetapi build dan perilaku iPhone belum terverifikasi pada lingkungan Windows ini. Pemilihan hanya membagikan data yang dipilih, tanpa akses massal buku alamat: [kontrak Apple](https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller). Akses web membutuhkan konteks aman, browser yang mendukung, dan tindakan pengguna: [spesifikasi Contact Picker](https://www.w3.org/TR/contact-picker/). Tidak ada pembacaan massal buku alamat.

## Nomor dan platform telepon

Normalisasi hanya menghapus spasi, tanda kurung, titik, dan tanda hubung. Awalan `0`, `00`, atau `+` tidak dikonversi. Aturan sintaks bersama menerima 3–15 digit tanpa `+`, atau `+` diikuti digit pertama 1–9 dan total 8–15 digit. Ini menerima nomor layanan pendek, rumah, daerah, HP, +62, dan bentuk internasional; bukan validasi bahwa negara/operator/nomor tersebut benar-benar aktif. Bentuk `tel:`, ekstensi, huruf, `*`, `#`, `;`, serta karakter perintah ditolak. Kotlin menggunakan aturan yang sama.

| Platform | Tindakan | Batas |
| --- | --- | --- |
| Android | MethodChannel `ranah/phone_dialer`, ACTION_DIAL | Pengguna menekan panggil di aplikasi Telepon |
| iOS | url_launcher, `tel:` | Bergantung perangkat dan keputusan iOS; belum diuji pada iPhone |
| Web | url_launcher web, `tel:` | Bergantung handler browser/OS dan batas tindakan pengguna |

Jika pembuka gagal, tampil dialog nomor yang dapat dipilih/disalin. Sebagian browser tidak melaporkan kegagalan handler eksternal secara andal. Jika konfirmasi suara tidak diizinkan membuka handler, gunakan tombol manual.

ACTION_CALL untuk kontak pribadi dievaluasi tetapi tidak diaktifkan. Ia membutuhkan CALL_PHONE dan izin runtime tambahan; ACTION_CALL tidak dapat dipakai untuk nomor darurat. ACTION_DIAL tetap jalur default untuk seluruh kontak. [Kontrak Android](https://developer.android.com/reference/android/content/Intent#ACTION_CALL).

## Pengujian dan benchmark

Lihat [hasil QA suara](../qa/VOICE_TEST_RESULTS.md), [cara menjalankan](../qa/RUNNING_TESTS.md), dan [checklist Android](../qa/ANDROID_MANUAL_CHECKLIST.md).

Belum tersedia korpus audio Indonesia dengan transkrip rujukan dalam tugas ini. WER/CER, akurasi intent berbasis audio, akurasi pemilihan kontak akustik, salah tujuan, latensi median/p95 STT/TTS, dan keberhasilan konfirmasi pada perangkat nyata **belum diukur**. Tes parser teks dan mock browser tidak disebut benchmark audio.

STT meminta locale Indonesia; konfigurasi mendengarkan tetap 30 detik dengan pause 4 detik, bergantung batas OS. Tidak mengaktifkan `onDevice` secara paksa. Plugin 7.5.0 menyediakan opsi permintaan onDevice tetapi dukungan/paket bahasa perangkat belum diverifikasi. Tidak ada klaim STT offline. TTS Indonesia juga bergantung voice terpasang.

Level suara opsional dari engine memodulasi besar gelombang. Nilainya berbeda antarplatform dan bukan meter dB terkalibrasi. Tanpa callback level, gelombang hanya indikator status. Reduced motion menghentikan gerakan.
