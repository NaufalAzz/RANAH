# Pengujian Suara pada Android fisik

Checkpoint STT 6 Desember 2026: Samsung SM-A366B terdeteksi lewat ADB, Android 17/API 37, izin mikrofon diberikan dan layanan Google terdeteksi. Hasil inisialisasi/locale dan ucapan pengguna dicatat terpisah pada [ANDROID_STT_FIX](ANDROID_STT_FIX.md); tidak otomatis mengisi checklist panggilan/privasi di bawah.

Tambahan tahap privasi: jalankan checklist [CONTACT_PRIVACY](CONTACT_PRIVACY.md#pemeriksaan-perangkat-fisik-yang-masih-wajib) sebelum menilai fitur siap digunakan. Migrasi, autentikasi perangkat, relock, penyimpanan terenkripsi, backup dan screenshot masih belum diverifikasi fisik. Seluruh kasus perangkat pada dokumen ini tetap belum dijalankan kecuali kemudian diisi penguji dengan bukti.

Status seluruh kasus di bawah: **BELUM DIUJI pada HP fisik**. Tes otomatis memakai mock; kompilasi bukan bukti telepon tersambung. Gunakan hanya nomor pribadi milik penguji atau orang yang sudah menyetujui pengujian. Jangan melakukan panggilan percobaan ke nomor darurat/bantuan.

## Menjalankan aplikasi

Aktifkan Developer options dan USB debugging, sambungkan USB lalu terima otorisasi laptop pada HP. Dari PowerShell:

```powershell
cd C:\laragon\www\RANAH\ranah-api
php artisan serve --host=0.0.0.0 --port=8000
```

Terminal lain:

```powershell
cd C:\laragon\www\RANAH\ranah_mobile
flutter devices
flutter pub get
flutter run -d <ID_ANDROID> --dart-define=RANAH_API_BASE_URL=http://10.112.139.25:8000/api
```

Laptop dan HP harus terhubung jaringan yang dapat saling mengakses; pastikan IP laptop masih `10.112.139.25` dan firewall mengizinkan port API pada jaringan yang dipakai. Jika memakai USB tanpa jaringan bersama, `adb reverse tcp:8000 tcp:8000` lalu gunakan base URL `http://127.0.0.1:8000/api`. Define tersebut diverifikasi pada api_service.dart. HTTP hanya diizinkan manifest debug yang tersedia; build release memerlukan HTTPS. Setelah perubahan manifest/Kotlin, hentikan aplikasi dan `flutter run` ulang; hot reload/restart tidak memperbarui native.

## Urutan aman

| ID | Langkah | Hasil yang harus diperiksa |
| --- | --- | --- |
| DC-P01 | Instal/build baru dengan data bersih pada perangkat uji; buka Menu | Panggilan langsung nonaktif; tidak ada permintaan izin Telepon saat startup |
| DC-P02 | Kontak Darurat: tambah kategori Pribadi, nomor yang menyetujui uji, alias mama/bunda | Nama dan digit tersimpan tepat; sumber tambahan pengguna; tidak terverifikasi resmi |
| DC-P03 | Suara: izinkan mikrofon, ucapkan “tolong telepon mama” | Nama/alias cocok; nama, nomor dan mode terlihat; tujuan dibacakan bila TTS Indonesia tersedia |
| DC-P04 | Ucapkan “batal” dan “jangan telepon mama” pada percobaan terpisah | Tidak ada tindakan telepon; tidak ada panggilan akibat negasi |
| DC-P05 | Ulangi dengan dua kontak bernama sama atau dua nomor | Harus memilih tujuan; tidak langsung memilih nomor atau menelepon |
| DC-P06 | Mode default, ucapkan “ya, telepon” | Dialer berisi digit tepat; belum menelepon. Kembali tanpa menekan Call |
| DC-P07 | Tunggu >30 detik, tutup panel, atau pindah aplikasi saat konfirmasi; coba konfirmasi lama | Permintaan batal; tidak terjadi panggilan. Periksa juga pergantian nama, nomor dan kategori pada widget test |
| DC-P08 | Menu → Pengaturan Suara: aktifkan toggle, tolak izin | Toggle tetap nonaktif, status izin jelas; suara tetap membuka dialer |
| DC-P09 | Tolak izin hingga Android tidak menawarkan dialog; coba aktifkan lagi | Petunjuk pengaturan aplikasi terlihat; tidak memaksa dialog atau panggilan. Cara penolakan permanen berbeda menurut versi Android |
| DC-P10 | Aktifkan izin Telepon melalui sistem jika diperlukan, aktifkan toggle | Toggle aktif; restart aplikasi, preferensi tetap tersimpan |
| DC-P11 | Kontak pribadi yang setuju: ucapkan permintaan, cocokkan **seluruh digit**, ucapkan “ya, telepon” | Mikrofon/TTS berhenti sebelum penyerahan; Android diminta memulai satu panggilan. Catat terpisah permintaan diserahkan, UI panggilan muncul, berdering dan tersambung |
| DC-P12 | Ulangi satu kali dengan tombol “Telepon sekarang” | Satu permintaan; ketukan ganda tidak membuat dua panggilan. Akhiri melalui aplikasi telepon |
| DC-P13 | Nonaktifkan toggle, ulangi konfirmasi | Kembali ke dialer; restart tidak mengaktifkan ulang |
| DC-P14 | Cabut izin Telepon melalui Android ketika fitur tersimpan aktif | Aplikasi tidak memaksa izin saat konfirmasi; kembali ke dialer, tanpa klaim tersambung |
| DC-P15 | Perangkat tanpa fitur panggilan/handler, atau telepon dinonaktifkan pada perangkat uji | Fitur tidak tersedia/pesan fallback. Salin nomor tersedia jika dialer gagal. Jangan sengaja mengulang panggilan ketika status tidak pasti |
| DC-P16 | Nomor layanan pendek/darurat/resmi dan kategori bantuan | Gunakan hanya mock untuk konfirmasi eksekusi. Pada HP cukup periksa pilihan mode sebelum menekan konfirmasi, lalu batal. Tidak ada panggilan uji ke layanan bantuan |
| DC-P17 | Putus internet setelah kontak tersimpan | CRUD/pencarian lokal tetap tersedia. Catat apakah STT/TTS membutuhkan unduhan/jaringan; jangan menyimpulkan semua perangkat mendukung offline. Telepon seluler memerlukan layanan operator meski data internet mati |
| DC-P18 | Bahasa Indonesia dengan noise ringan/sedang, volume dan jarak mic berbeda | Catat transkrip, intent dan target; jangan lanjut jika salah. Noise tidak boleh memicu konfirmasi dari TTS |
| DC-P19 | Ukuran font 200%, TalkBack, reduced motion | Toggle, tooltip, tombol konfirmasi/batal, status dan nomor dapat dijangkau; gelombang berhenti saat reduced motion; target dibaca urut |
| DC-P20 | TTS Indonesia tidak tersedia atau izin mikrofon ditolak | Penjelasan dan kontrol manual tetap tersedia; kegagalan menghentikan audio membatalkan tindakan telepon |

## Mengukur pengenalan dan latensi

Catat model HP, Android/build SHA, bahasa STT/TTS, voice pack, operator/SIM, koneksi, lingkungan/noise, frasa rujukan, transkrip final, kontak/nomor yang dipilih, hasil dan waktu. Jangan menyimpan nomor pribadi lengkap dalam laporan publik; periksa digit asli secara lokal lalu samarkan pada laporan.

Gunakan stopwatch/video berizin: tandai akhir ucapan, transkrip final terlihat, tujuan muncul, selesai TTS, akhir konfirmasi, penyerahan ke Android, UI telepon muncul. Hitung selisih untuk tiap tahap, bukan satu angka yang mencampur jaringan dan operator. Ulangi kumpulan frasa yang sama pada lingkungan tenang/bising dan online/offline. Laporkan jumlah sampel, median dan p95 hanya setelah datanya tersedia. WER/CER membutuhkan transkrip rujukan; uji parser teks tidak mengukur akurasi mikrofon.

Jangan otomatis mengulang ketika penyerahan panggilan timeout atau tidak pasti. Periksa aplikasi telepon dahulu. Pembatalan RANAH hanya berlaku sebelum dispatch; RANAH tidak mengakhiri panggilan yang sudah diserahkan ke Android.

## Catatan hasil

Isi tabel dengan tanggal, perangkat/build, ID kasus, hasil aktual, bukti berizin dan bug. Seluruh baris DC-P01–DC-P20 belum dieksekusi oleh agen. iPhone, browser pada HP, dialog izin Android nyata dan layanan operator belum terverifikasi.
