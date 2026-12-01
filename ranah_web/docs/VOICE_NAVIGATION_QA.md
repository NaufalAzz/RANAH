# Navigasi Suara Web

## Perubahan

- Label tombol **Suara** tetap satu baris dan memakai padding/font yang sama dengan navigasi lainnya. Tooltip tetap menjelaskan fungsi dan contoh perintah.
- Petunjuk Beranda menjelaskan penggunaan, dapat ditutup atau langsung membuka panel. Pilihan disimpan pada `localStorage` dengan kunci `ranah.voice-navigation-hint.v1`. Jika penyimpanan diblokir, petunjuk tetap dapat ditutup pada kunjungan berjalan.
- Petunjuk berada dalam scroll Beranda, sehingga tidak menambah tinggi tetap header/shell.
- Panel web memakai judul **Mau buka fitur apa?** dan contoh perintah **buka peta** / **buka panduan**.
- Gelombang menyebar dari ikon mikrofon selama capture aktif. Begitu capture berhenti, gelombang berhenti dan status menjadi **Mencari fitur** hingga hasil final diterima. Status capture berasal dari `VoiceCaptureActivity` pada engine, bukan dugaan berdasarkan munculnya teks parsial.
- Ikon sian: mendengarkan; kuning dengan jam pasir: persiapan/pemrosesan; hijau dengan centang: tujuan ditemukan; kuning dengan simbol daftar: beberapa pilihan; merah muda dengan tanda tanya/peringatan: tidak dikenali/gagal. Pesan teks tetap menjelaskan hasil, sehingga warna bukan satu-satunya petunjuk.
- Gelombang adalah penanda capture aktif, bukan visualisasi volume suara. Tidak ada persentase atau penundaan pencarian buatan.
- Kontrol ukuran teks mengambang disembunyikan selama modal suara terbuka agar tidak menutupi status pada layar sempit; kontrol kembali setelah modal ditutup dan ukuran teks yang dipilih tetap berlaku.

Pencocokan perintah lokal berlangsung sinkron ketika hasil final tiba. Indikator pembukaan hanya aktif selama proses pembukaan yang sudah ada, termasuk penghentian sesi dan konfirmasi suara. Hasil parsial tidak membuka halaman. Perintah ambigu menampilkan pilihan; kegagalan, selesai tanpa tujuan, dan pembatalan menghentikan indikator.

Panel berasal dari paket `ranah_accessibility`. Opsi baru `explainNavigation` aktif hanya pada pemanggilan web; nilai bawaan `false` mempertahankan tampilan pemanggil lain. Sumber `ranah_mobile`, backend, serta database tidak diubah.

## Alasan tampilan dan aksesibilitas

Warna, ikon mikrofon, dan bentuk panel mengikuti RANAH yang sudah ada. Indikator menunjukkan aktivitas yang sebelumnya tidak terlihat; petunjuk memberi penjelasan yang dapat dibaca tanpa hover. Target tombol minimal 48 piksel. Status memakai live region, spinner dekoratif dikecualikan dari pembacaan, dan animasi berhenti ketika preferensi pengurangan gerakan aktif. Teks navigasi diperiksa pada pembesaran 130%.

Label panjang dua baris dikembalikan menjadi **Suara** sesuai revisi pengguna. Tes header memakai Roboto produksi dan memeriksa label tidak terpotong pada 130%. Animasi gelombang tidak berjalan ketika preferensi pengurangan gerakan aktif; ikon dan status tetap tersedia. Kontras ikon hasil pada warna bagian dalam mikrofon yang diperiksa: hijau 4,14:1 dan merah muda 3,83:1, melampaui ambang ikon 3:1.

## Pengujian

Tes `voice_feedback_test.dart` memakai mesin suara terkendali untuk memeriksa persiapan tertunda, ucapan parsial, capture berhenti sebelum hasil final, pembukaan tertunda, kesalahan izin, hasil tidak dikenali, beberapa pilihan, pembatalan dengan hasil terlambat, sesi selesai, serta persistensi petunjuk. `voice_microphone_test.dart` memeriksa gelombang berjalan/berhenti, warna dan simbol hasil, serta pengurangan gerakan. Tes integrasi web tetap memastikan tujuan suara membuka halaman mitigasi yang sebenarnya.

Hasil otomatis:

- Analyzer web dan paket aksesibilitas: **No issues found**.
- Suite web revisi gelombang: **137 PASS, 9 SKIP lama, 0 FAIL** (`waves-web-tests.jsonl`), termasuk pemulihan kontrol ukuran teks setelah modal ditutup.
- Suite paket aksesibilitas: **56 PASS, 0 SKIP, 0 FAIL** (`waves-shared-tests.jsonl`).
- Build debug web dengan `--no-wasm-dry-run`: berhasil (`waves-build.txt`).

Pemeriksaan browser menggunakan Chrome headless dan **event Web Speech simulasi**, bukan rekaman mikrofon fisik atau keberhasilan layanan pengenalan suara eksternal. Log dan screenshot lokal berada di `build/render-audit/voice-*`.

Rangkaian browser revisi memakai `waves-browser.mjs` pada Chrome 158.0.8127.37 (SwiftShader/CanvasKit lokal). Screenshot meliputi 1440×900, 1366×768, 1280×720, 1024×768, 768×1024, 390×844, dan 320×720, serta ukuran teks 130% melalui keyboard. Hasil akhir disimpan di `waves-browser.json`. Warna hijau dan transisi pembukaan diuji dengan hasil final dan konfirmasi suara tertunda pada widget test; pemeriksaan browser mensimulasikan capture aktif, capture selesai, pencarian dan hasil tidak dikenali.

Rangkaian browser final selesai dengan exit **0**, tanpa error konsol/page. Dua frame capture diperiksa untuk gelombang menyebar; screenshot pemrosesan memperlihatkan gelombang berhenti dan ikon kuning, lalu screenshot hasil tidak dikenali memperlihatkan ikon merah muda. Pada 320 piksel/130%, status tidak tertutup kontrol ukuran teks; kontrol kembali setelah modal ditutup.

Pengenalan dari mikrofon fisik, akurasi ucapan nyata, dan layanan suara eksternal belum diuji. Tidak ada klaim keberhasilan layanan tersebut berdasarkan simulasi ini.
