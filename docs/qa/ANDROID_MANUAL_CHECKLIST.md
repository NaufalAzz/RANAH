# Checklist HP Android fisik

Tambahan privasi kontak: seluruh delapan langkah pada [CONTACT_PRIVACY](../voice/CONTACT_PRIVACY.md#pemeriksaan-perangkat-fisik-yang-masih-wajib) masih **belum dijalankan**. Cakupan: migrasi aman, penyimpanan native/log, autentikasi gagal/batal, dua menit/latar aplikasi, callback telepon lama, kontak resmi saat terkunci, backup/transfer, kehilangan key, screenshot/recents, dan aksesibilitas. Gunakan kontak fixture dan nomor uji milik penguji, bukan nomor darurat.

**Status checklist menyeluruh: BELUM DIJALANKAN pada perangkat fisik.** Checkpoint STT Samsung SM-A366B pada 6 Desember 2026 dicatat di [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md), termasuk pemeriksaan ADB yang sudah dilakukan dan hasil ucapan bila tersedia. Pemeriksaan setup tersebut tidak mengisi skenario lain di bawah. Emulasi Pixel 7 Playwright dan widget test tidak mengisi checklist ini. Isi hasil hanya setelah tindakan dilakukan pada HP; lampirkan screenshot/log yang tidak memuat data pribadi.

Catat sebelum mulai: tanggal/jam, penguji, merek/model HP, versi Android/Chrome, commit SHA, debug APK atau browser web, URL API, jenis jaringan, izin awal, dan lokasi umum pengujian. Gunakan identitas/foto pengujian, bukan laporan kejadian sungguhan.

## Menyiapkan koneksi

Pastikan Android SDK/adb tersedia. Pilihan yang menjaga data aplikasi tetap terpisah: hubungkan USB, aktifkan USB debugging, izinkan laptop, lalu gunakan server QA terisolasi.

```powershell
# Terminal 1, root; database/storage baru, biarkan berjalan
node scripts/qa-api-server.mjs

# Terminal 2, root
adb devices
adb reverse tcp:18000 tcp:18000
flutter devices
cd ranah_mobile
flutter pub get
flutter run -d <ID-HP> --dart-define=RANAH_API_BASE_URL=http://127.0.0.1:18000/api
```

`<ID-HP>` harus diganti ID yang benar. Debug Android mengizinkan HTTP lewat manifest debug; ini tidak membuktikan APK release dapat memakai HTTP. Untuk release gunakan endpoint HTTPS dan konfigurasi deployment yang sesuai.

Untuk browser HP dengan QA web yang sama:

```powershell
# Root, build dahulu; server API terminal 1 tetap hidup
npm run build:qa
node scripts/qa-web-server.mjs

# Terminal lain
adb reverse tcp:18080 tcp:18080
```

Buka `http://127.0.0.1:18080` pada Chrome HP. API dan web tetap loopback melalui USB, dengan database QA terisolasi. Server ini tidak perlu membuka port LAN. Port forwarding Android didokumentasikan pada [Chrome DevTools](https://developer.chrome.com/docs/devtools/remote-debugging/local-server).

Jika khusus ingin mengakses lewat Wi-Fi dan IP laptop **10.112.139.25**, jalankan API dev pada `0.0.0.0:8000`, web pada `0.0.0.0:5000`, definisikan URL API `http://10.112.139.25:8000/api`, dan izinkan origin tepat `http://10.112.139.25:5000` melalui `RANAH_CORS_ALLOWED_ORIGINS` di lingkungan API dev. Pertahankan origin lain yang masih diperlukan; jalankan `php artisan config:clear` jika konfigurasi di-cache. Pastikan HP/laptop satu jaringan dan firewall mengizinkan port dev tersebut. Gunakan database khusus QA sebelum mengirim formulir. Koneksi ini belum diuji dalam sesi ini.

```powershell
# Dari ranah-api, lingkungan dev dengan database QA
php artisan serve --host=0.0.0.0 --port=8000

# Terminal lain, dari ranah_web
flutter run -d web-server --web-hostname=0.0.0.0 --web-port=5000 --dart-define=RANAH_API_BASE_URL=http://10.112.139.25:8000/api
```

Buka `http://10.112.139.25:5000`. HTTP lewat IP LAN bukan secure context untuk geolocation browser; gunakan HTTPS yang dipercaya HP atau USB loopback untuk menguji GPS web. Penolakan GPS akibat konteks HTTP tidak boleh langsung dicatat sebagai cacat aplikasi. Lihat [persyaratan Geolocation API](https://developer.mozilla.org/en-US/docs/Web/API/Geolocation_API).

## Eksekusi manual

Semua baris berstatus **BELUM DIUJI**. Isi Actual result, PASS/FAIL/BLOCKED, dan bukti setelah eksekusi.

| ID | Tindakan pada HP | Expected result | Actual / status / bukti |
| --- | --- | --- | --- |
| A01 | Buka aplikasi, navigasikan semua menu dan kembali | Tujuan benar, tidak crash, konten dapat digulir | BELUM DIUJI |
| A02 | Potret/lanskap, ukuran font sistem besar, keyboard terbuka | Tidak ada konten/tombol tertutup atau teks meluap; legenda tetap terbaca | BELUM DIUJI |
| A03 | Buka peta sebelum memberi izin lokasi | Peta gunung tampil; GPS diminta setelah aksi pengguna | BELUM DIUJI |
| A04 | Izinkan lokasi presisi, tekan Temukan Lokasi Saya | Koordinat/marker sesuai lokasi nyata dalam toleransi akurasi yang ditampilkan; bukan titik contoh | BELUM DIUJI |
| A05 | Tolak izin sekali lalu tolak permanen | Pesan izin dapat dipahami, aplikasi tetap dapat dinavigasi, tidak mengarang koordinat | BELUM DIUJI |
| A06 | Matikan layanan lokasi atau gunakan lokasi perkiraan | Pesan gagal/akurasi rendah sesuai kondisi; tidak menyatakan lokasi aman tanpa data | BELUM DIUJI |
| A07 | Refresh lokasi web atau kembali lalu temukan lagi pada native | Fix baru dibaca, marker/koordinat diperbarui; respons lama tidak menimpa lokasi baru | BELUM DIUJI |
| A08 | Pan/zoom/pinch peta, ketuk marker gunung | Interaksi lancar, marker cocok identitas gunung, laporan cocok ID server | BELUM DIUJI |
| A09 | Putuskan jaringan setelah peta terbuka, coba lokasi/analisis | UI tetap dapat digunakan; timeout/unknown jelas; tidak memberi rekomendasi keberhasilan palsu | BELUM DIUJI |
| A10 | Pulihkan jaringan, ulangi aksi lokasi | Layanan dapat dicoba kembali; catat hasil riil masing-masing penyedia beserta waktu | BELUM DIUJI |
| A11 | Bandingkan Siaga dengan data API yang benar-benar diterima | Status/sumber/periode/rekomendasi sesuai respons; NoData bukan jaminan aman | BELUM DIUJI |
| A12 | Tekan lama ikon bantuan, ketuk ikon info, gunakan TalkBack | Tooltip dapat diakses, label aksi terbaca, fokus dan aksi utama tetap bekerja | BELUM DIUJI |
| A13 | Submit pengaduan kosong, telepon berhuruf, deskripsi pendek | Error pada field, tidak ada POST yang diterima | BELUM DIUJI |
| A14 | Pilih foto galeri/kamera, batal, tolak izin, pilih ukuran berlebih | Tidak crash, pembatalan aman, maksimum tiga foto dan 5 MB/foto ditegakkan | BELUM DIUJI |
| A15 | Isi laporan QA valid tanpa lalu dengan persetujuan | Persetujuan wajib, submit valid memberi referensi penerimaan dari API QA | BELUM DIUJI |
| A16 | Ketuk kirim berulang ketika jaringan lambat | Kontrol terkunci, satu proses, tidak menggandakan laporan untuk retry payload sama | BELUM DIUJI |
| A17 | Putus jaringan saat kirim, pulihkan, kirim ulang | Isian/foto tetap, tidak ada sukses palsu; verifikasi ID dan jumlah record pada DB QA | BELUM DIUJI |
| A18 | Gunakan pencarian/filter berita, detail, notifikasi dan cache offline | Data dan keadaan kosong/gagal sesuai; cache tidak disajikan sebagai data live | BELUM DIUJI |
| A19 | Buka panduan mitigasi/Siaga, kembali, tekan kontak lalu Batal | Panduan tampil, dialog konfirmasi dan pembatalan bekerja; tidak melakukan panggilan darurat untuk tes | BELUM DIUJI |
| A20 | Coba suara Bahasa Indonesia, tolak mikrofon, buka/tutup berulang | TTS/STT nyata bekerja jika engine tersedia; jika tidak, pesan dan navigasi cadangan berfungsi | BELUM DIUJI |
| A21 | Uji browser HP melalui LAN dan USB/HTTPS secara terpisah | Catat CORS/HTTP/secure-context aktual; jangan menyamakan kegagalan konfigurasi dengan GPS perangkat | BELUM DIUJI |

Hentikan server dengan Ctrl+C sesudah tes. Simpan log pengujian dan run ID; hapus port forwarding khusus tes dengan `adb reverse --remove tcp:18000` dan `adb reverse --remove tcp:18080` bila sudah tidak diperlukan. Tidak ada record aplikasi utama yang perlu dihapus.

## Suara dan kontak tambahan (belum diuji pada HP)

Gunakan kontak pribadi milik penguji yang bersedia. Untuk nomor darurat, batalkan sebelum membuka dialer; jangan tekan panggil.

| ID | Pemeriksaan | Expected | Status |
| --- | --- | --- | --- |
| V-A01 | Tambah/edit/hapus pribadi dan bantuan daerah, alias, favorit | Tersimpan lokal; label tambahan tidak resmi | BELUM DIUJI |
| V-A02 | Mode pesawat setelah aplikasi terbuka, cari alias, restart aplikasi | Kontak lokal tersedia; catat STT offline secara terpisah | BELUM DIUJI |
| V-A03 | Pilih satu kontak perangkat, batal lalu pilih/simpan | Hanya pilihan opt-in; tidak membaca massal atau upload | BELUM DIUJI |
| V-A04 | Telepon mama, ya telepon; periksa nomor dialer | Target benar; hanya ACTION_DIAL, tidak otomatis tersambung | BELUM DIUJI |
| V-A05 | Ucapkan batal, tunggu 30 detik, tutup panel, callback terlambat | Tidak ada pembukaan dialer oleh request lama | BELUM DIUJI |
| V-A06 | Nama sama dan beberapa nomor | Pilihan tujuan eksplisit | BELUM DIUJI |
| V-A07 | Nomor pendek/rumah/HP/+62 | Normalisasi tidak mengubah tujuan; gunakan mock untuk darurat | BELUM DIUJI |
| V-A08 | Izin ditolak, jaringan putus, bahasa/voice tidak tersedia | Error jujur dan tombol manual; tidak macet | BELUM DIUJI |
| V-A09 | TTS membacakan target, lalu konfirmasi | TTS tidak masuk kembali sebagai perintah | BELUM DIUJI |
| V-A10 | TalkBack, keyboard, teks 200%, reduced motion | Nama/status terbaca dan kontrol terjangkau | BELUM DIUJI |
| V-A11 | Browser HP via HTTP LAN vs HTTPS/localhost | Catat secure-context dan dukungan picker/mikrofon; jangan klaim semua browser mendukung | BELUM DIUJI |

Tidak ada benchmark audio nyata yang dijalankan. [Protokol dan hasil](VOICE_TEST_RESULTS.md).
