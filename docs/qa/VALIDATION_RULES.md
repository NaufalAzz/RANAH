# Aturan validasi dan proses

STT Android (6 Desember 2026): pencocokan bahasa menerima `id`/`in` beserta separator/kapitalisasi valid, mempertahankan tag layanan, dan menolak nama bahasa yang hanya berawalan mirip. Daftar kosong/tidak lengkap/gagal/timeout memicu satu permintaan eksplisit `id-ID`, bukan fallback Inggris. Error bahasa ditentukan respons layanan; retry tidak menghapus pemeriksaan izin/layanan. Timeout startup delapan detik dan timeout panel 40 detik menghentikan sesi. Membuka pengaturan membatalkan sesi serta permintaan panggilan tertunda. Detail: [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md).

Privasi kontak: mutasi, editor, pencarian dan konfirmasi telepon tambahan memeriksa `ContactRepository.restricted`; cache dan pencarian dibersihkan saat terkunci. Penghapusan massal memerlukan dialog konfirmasi dan gagal tanpa mengubah state jika penulisan gagal. Native Android menolak ACTION_CALL saat vault terkunci tanpa fallback. Migrasi native menghapus plaintext hanya setelah readback cocok; error tidak memuat payload. Detail aturan/keterbatasan: [CONTACT_PRIVACY](../voice/CONTACT_PRIVACY.md). Konfirmasi 30 detik, validasi identitas/nomor dan deduplikasi panggilan lama tetap berlaku.

## Pengaduan

| Field | Aturan frontend dan backend | Pesan / hasil gagal |
| --- | --- | --- |
| Nama | Wajib, trim, teks, maksimal 150 karakter Unicode | Nama pelapor wajib diisi / maksimal 150 karakter. |
| Email pelapor | Wajib di form Web/Android; trim, maksimal 254 karakter; API memvalidasi format RFC dan menolak karakter kontrol | Masukkan alamat email yang valid. Format tidak membuktikan kepemilikan. |
| Telepon lama | API masih menerima telepon sebagai pengganti email untuk klien lama; minimal 8 digit, maksimal 30 karakter | Masukkan nomor telepon yang valid. Tidak muncul di form baru. |
| Kategori | Masalah aplikasi, Data tidak akurat, Saran fitur, Lainnya. API masih menerima kategori lama | Pilih kategori yang tersedia. |
| Halaman atau fitur | Wajib, trim, teks, maksimal 255 karakter; field API tetap `lokasi_kejadian` | Error dekat field, tanpa menghapus input. |
| Deskripsi masalah | Wajib, trim, 10–10.000 karakter Unicode | Error dekat field, tanpa menghapus input. |
| Persetujuan | Diperlukan sebelum kirim; API `accepted` | Error dekat checkbox; request tidak dikirim jika frontend belum mendapat persetujuan. |
| Foto | Opsional, paling banyak 3; JPG/JPEG, PNG, WebP; maksimal 5 MB per file | Frontend memeriksa ukuran/tipe yang tersedia; backend memeriksa file, isi gambar, MIME dan ukuran sebagai pemeriksaan utama. |
| Koordinat API | Opsional; jika satu diisi, pasangannya wajib; lintang -90…90, bujur -180…180 | 422; tidak menyimpan laporan. |
| Kunci retry | Opsional untuk kompatibilitas; 32 karakter heksadesimal acak | Format salah → 422; kunci sama/data berbeda → 409. |

Validator frontend berada pada `ComplaintValidation` di paket bersama. Validasi API tetap menjadi pemeriksaan utama. File aplikasi disimpan pada disk `local`, bukan URL publik. Pengaturan PHP `upload_max_filesize` dan `post_max_size` harus mendukung batas unggahan aplikasi.

## Ketentuan proses pengaduan

1. Frontend menolak kirim ketika request atau pemilih file masih berjalan, memvalidasi isian, lalu meminta persetujuan yang sudah ada pada formulir.
2. Field, kategori, checkbox, pemilih dan penghapus foto dikunci selama kirim; tombol memuat teks proses.
3. Dalam sesi aplikasi, data sama yang dicoba ulang mempertahankan `submission_key`. Data berubah atau kuitansi sukses dikonfirmasi menghasilkan kunci baru.
4. Backend memvalidasi seluruh data sebelum menyimpan file. SHA-256 payload dan isi lampiran dihubungkan dengan kunci unik pada tabel pengaduan.
5. Kunci sama/hash sama mengembalikan kuitansi yang sama tanpa membuat record/file baru. Unique index juga melindungi benturan insert; file percobaan yang gagal dibersihkan.
6. Insert DB menggunakan transaksi. Kegagalan insert menghapus file yang sudah disimpan dan tidak memberikan kuitansi sukses.
7. Kuitansi hanya diterima frontend pada HTTP 201 dengan `success=true`, ID dan waktu penerimaan yang dapat dibaca. Timeout, 422, 429, respons rusak dan status lain tidak menampilkan sukses.
8. Input tetap berada pada controller setelah gagal. Setelah sukses, form termasuk dropdown direset. Penerimaan laporan tidak dianggap sebagai penanganan bencana selesai.
9. Timestamp penerimaan ditetapkan server; field tambahan seperti status, ID atau timestamp dari klien tidak digunakan untuk mass assignment.
10. Batas pengaduan: 5 percobaan/menit/IP, 20 percobaan/jam/IP, dan 3 percobaan/jam untuk pasangan email+IP. Huruf besar/kecil pada email memakai kuota sama. Retry juga dihitung. HTTP 429 memberi `Retry-After` saat tersedia; form tetap terisi. Klien lama tanpa kunci tetap diterima, sehingga deduplikasi untuk klien tersebut tidak dijamin.
11. SMTP memakai alamat RANAH sebagai `From`. Email pelapor hanya menjadi `Reply-To` untuk tim RANAH; tidak dikirimi balasan otomatis. Pengulangan dengan kunci yang sama tidak mengirim notifikasi lagi. Kegagalan SMTP tidak membatalkan laporan yang tersimpan.

Kunci retry saat ini hidup dalam sesi objek repository/API, belum disimpan melewati restart aplikasi. Format telepon ini memeriksa bentuk, bukan membuktikan kepemilikan nomor. Teks diperlakukan sebagai teks oleh Flutter; tidak mengeksekusi HTML dan tidak menambahkan aturan pemblokiran kata yang tidak diminta.

## Proses lain yang dipertahankan dan diuji

| Modul | Pemeriksaan yang tersedia |
| --- | --- |
| Lokasi/peta | Koordinat finite, rentang global, akurasi tidak negatif; izin dan timeout lokasi; API memvalidasi angka/rentang. |
| Routing | ID tujuan `node/angka` atau `way/angka`, tujuan harus ada, Point diperlukan untuk routing; area tanpa titik akses tidak dibuatkan rute; upstream gagal ditangani. |
| Berita | Hanya published, waktu publikasi sudah tiba, peringatan belum berakhir; detail tidak ditemukan → 404; gambar membatasi MIME dan path traversal. |
| Notifikasi | Sumber BMKG dan relevansi Sumatera Barat; gempa masih dalam rentang waktu; peringatan aktif; draft/future/expired ditolak dari feed. |
| Prakiraan | Format ADM4 sesuai route dan terdaftar; interval kedaluwarsa disaring, data lama/kosong dijelaskan. |
| Gunung | Hanya aktif, detail harus ada, laporan terhubung pada gunung; ingest menjaga identitas sumber dan tidak mengarang waktu sumber. |
| Tanggal filter | DateRangePicker Flutter menghasilkan rentang terurut; tidak ada formulir tanggal publik yang menyimpan perubahan DB. |
| Kontak | Konfirmasi panggilan dan pembatasan nomor belum terverifikasi tetap berlaku. |
| Hak akses | `/api/user` memakai Sanctum; pembacaan/penghapusan pengaduan publik tidak tersedia; halaman admin hanya pratinjau. |

Tidak ada login pelapor, verifikasi kepemilikan email, perubahan status pengaduan, endpoint CRUD admin, atau penghapusan data berelasi publik.

## Migrasi

Migration `2026_11_30_083333_add_submission_identity_to_pengaduan_table.php` menambahkan dua kolom nullable dan unique index. Record lama tetap dapat dibaca. Pada 30 November 2026 migration ini berhasil diterapkan secara khusus pada aplikasi lokal setelah konfigurasi `APP_ENV=local`, MySQL `127.0.0.1` dan status migration diperiksa. Tidak menambah atau menghapus record aplikasi untuk pengujian. Lingkungan lain perlu menjalankan `php artisan migrate` sebelum memakai klien baru.

Tes PHPUnit dan E2E tetap menjalankan migration pada database pengujian masing-masing. Database aplikasi tidak dipakai sebagai data pengujian.

Migration `2026_12_12_130320_add_email_pelapor_to_pengaduan_table.php` sudah diterapkan di MySQL lokal. Email nullable agar laporan lama tetap terbaca; telepon nullable untuk laporan baru. Rollback skema menolak penghapusan kolom bila ada email yang sudah tersimpan.

## Proses peta dan Siaga

Geolokasi tetap diminta lewat aksi pengguna; koordinat tidak valid ditolak. Alamat dan analisis memakai generation untuk mengabaikan respons lokasi lama. Analisis Siaga web/mobile kini memiliki timeout 40 detik; gagal atau timeout menghasilkan assessment unknown, tidak menyatakan aman, dan tidak menampilkan detail exception internal. Refresh eksplisit web menjalankan analisis baru meskipun koordinat sama. Tombol retry alamat tidak meminta GPS lagi. Lokasi tidak memicu routing/OSM pada alur Siaga aktif; tes legacy yang mengharapkan perilaku itu tetap SKIP dengan alasan terdokumentasi, bukan PASS. Lihat [audit peta](MAP_SKIP_AUDIT.md) dan [hasil runner](TEST_RESULTS.md).

## Suara dan nomor kontak

Nomor hanya menerima digit dan pemisah tampilan yang didokumentasikan; awalan 0/+62 tidak dikonversi. Bentuk akhir 3?15 digit atau + dengan 8?15 digit (digit awal 1?9). Ini validasi sintaks, bukan bukti nomor aktif. Aturan Dart/Kotlin disamakan. Nama wajib, alias terbatas, kategori tambahan hanya pribadi/daerah; tambahan pengguna tidak dapat memperoleh penanda resmi terverifikasi. Konfirmasi suara harus final, terikat nama+ID+nomor, berlaku 30 detik, dan sekali konsumsi. Data kontak rusak/gagal tulis tidak ditimpa diam-diam. [Rincian](../voice/README.md).
