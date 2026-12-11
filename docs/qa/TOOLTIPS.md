# Tooltip RANAH

Pengaturan privasi memakai tooltip pada toggle perlindungan (kredensial perangkat, tanpa PIN RANAH), penghapusan lokal (hanya kontak tambahan setelah konfirmasi), dan pintasan kontak menuju Menu. Status proses/error memakai live region dan label tombol eksplisit. Web menampilkan batas localStorage/DevTools secara langsung; tooltip bukan satu-satunya tempat penjelasan risiko. Keyboard/teks besar/reduced motion diuji melalui widget; TalkBack/VoiceOver fisik belum diverifikasi. Lihat [CONTACT_PRIVACY](../voice/CONTACT_PRIVACY.md).

## Komponen bersama

`RanahTooltip` dan `RanahTooltipFocus` berada di `packages/ranah_accessibility/lib/src/ranah_tooltip.dart`. Keduanya dipakai oleh web dan mobile tanpa dependency UI baru.

- Hover: jeda 350 ms; tooltip Material memiliki transisi fade bawaan.
- Keyboard: fokus kontrol memunculkan petunjuk; Escape dan pindah fokus menutup tooltip. `RanahTooltipFocus` juga mendukung tooltip IconButton lama.
- Sentuh: tekan lama; ikon informasi pada field juga bisa diketuk untuk memunculkan tooltip.
- Semantics: pesan menjadi deskripsi aksesibilitas kontrol. Tidak menambah tab stop pada pembungkus kontrol yang sudah dapat difokuskan.
- Overlay Material memungkinkan tooltip berada di atas container. Lebar maksimum komponen 280 px dan margin 12 px; penempatan Material menyesuaikan viewport.
- Latar `#172742`, teks putih, radius 8 px mengikuti warna dan ukuran komponen RANAH. Tidak mengubah layout atau navigasi aplikasi.

## Elemen yang menggunakan petunjuk

| Fitur | Elemen dan alasan |
| --- | --- |
| Ukuran teks web | Ikon tanpa label: menjelaskan pilihan ukuran untuk membaca. |
| Header web/mobile | Notifikasi dan jumlah informasi gempa. |
| Koneksi mobile | Ikon status online/offline menjelaskan apakah data dapat diperbarui. |
| Form pengaduan web/mobile | Ikon informasi telepon menjelaskan digit, kode negara dan batas panjang; deskripsi menjelaskan batas panjang dan privasi. |
| Foto pengaduan mobile | Penghapus foto dan alasan tidak dapat dihapus selama pengiriman. |
| Navigasi kembali web | Komponen `RanahBackButton` menggunakan tooltip bersama. |
| Gunung/laporan | Tooltip lama tombol kembali, muat ulang dan hapus pencarian mengikuti tema dan dukungan fokus bersama. |
| Notifikasi | Muat ulang daftar; tooltip lama tetap dipertahankan. |
| Carousel berita mobile | Tombol berita utama sebelumnya/berikutnya. |
| Peta/artwork | Nama gunung pada marker/artwork dan petunjuk marker yang sudah tersedia tetap dipertahankan. Marker manual memiliki perilaku sendiri; tidak mengklaim seluruh marker dapat diakses melalui Tab. |
| Suara/kontak/admin | Tutup suara, kontak bantuan dan keluar pratinjau yang sudah memiliki tooltip. |

Tombol yang sudah memiliki label jelas dan penjelasan di dekatnya tidak diberi petunjuk duplikat. Tidak menambahkan tombol tambah/edit/hapus database, grafik atau status workflow yang belum ada.

## Verifikasi

Tes `ranah_tooltip_test.dart` memeriksa hover, klik tetap bekerja, fokus keyboard, Escape, tekan lama pada layar 320×640, ketukan ikon informasi, nama aksesibilitas dan dukungan tooltip IconButton lama. Tes widget dan browser menguji integrasi kontrol ukuran teks serta alur formulir. Hasil aktual terdapat di `TEST_RESULTS.md`.

Kontras teks tooltip putih terhadap `#172742` dihitung dengan rumus luminans WCAG, lalu dicatat dalam hasil verifikasi. Perubahan ini tidak menjadi klaim audit aksesibilitas seluruh aplikasi.

## Pemeriksaan Anti-Slop pada perubahan ini

Arah visual memakai komponen RANAH yang sudah ada. ENERGY 1 / RHYTHM 1 / MOTION 1 berlaku untuk penambahan ini: informasi seperlunya, susunan halaman tetap, fade tooltip untuk menandai kemunculan petunjuk.

| Pemeriksaan | Status dan bukti |
| --- | --- |
| Hard Gate | Tooltip hover/fokus/sentuh, aksi tombol, label aksesibilitas dan warna memiliki pengujian; hasil browser terbaru ada di TEST_RESULTS.md. |
| Purpose Gate | PASS: bantuan telepon/deskripsi menjelaskan batas input, tooltip ikon menjelaskan aksi/status; warna dan radius mengikuti RANAH. |
| Liveliness | PASS pada lingkup penambahan: identitas dan hierarki halaman yang ada dipertahankan; perhatian diarahkan ke field bermasalah dan keadaan proses. |
| Craftsmanship | PASS pada kasus yang dieksekusi: analisis Flutter bersih, build JavaScript berhasil, validasi gagal mempertahankan input, retry tidak menggandakan data, dan klik ganda hanya mengirim satu request. |

Tes yang dilewati dan batas perangkat/platform dicatat terpisah pada `TEST_RESULTS.md`, bukan dianggap lulus oleh pemeriksaan ini.

Finalisasi peta mempertahankan gaya, warna, ikon dan hierarki yang ada. Perbaikan legenda hanya memberi batas Flexible agar teks membungkus pada lebar 360 piksel dengan skala 170%; tidak mengecilkan skala aksesibilitas atau menyembunyikan error layout. Tes ukuran besar yang semula menemukan overflow tetap aktif. Tooltip dan validasi tetap masuk regresi penuh; TalkBack dan sentuhan HP fisik masih memerlukan [checklist Android](ANDROID_MANUAL_CHECKLIST.md).

Pengujian browser juga memperketat helper input: gulir canvas, pastikan field fokus, ketik, dan pastikan nilai sebelum melanjutkan. Kegagalan awal tetap disimpan sebagai bukti investigasi; status akhir mengacu pada eksekusi ulang di TEST_RESULTS.md.

## Kontak dan suara

Kontrol favorit, salin, edit, hapus, dan tutup panel memiliki nama/tooltip spesifik terhadap kontak. Form menggunakan label tetap dan error teks. Status pencarian/konfirmasi memakai live region. Animasi mikrofon menghormati reduced motion; level engine jika tersedia hanya memodulasi indikator, bukan meter dB. Tes 320px/200% dan browser emulasi tidak menggantikan TalkBack/VoiceOver fisik.
