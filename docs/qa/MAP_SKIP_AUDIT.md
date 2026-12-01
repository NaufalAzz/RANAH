# Audit 25 tes peta yang sebelumnya dilewati

Seluruh 25 kasus awal memakai `skip: true` tanpa alasan. Alasan historis penulis tidak tersedia. Audit ini menjelaskan kecocokan assertion dengan source saat ini, bukan menebak alasan historis. Tidak ada kasus yang dihapus. Lima belas tes web diaktifkan kembali; sembilan web dan satu mobile tetap SKIP dengan rujukan audit pada source.

Halaman sekarang menampilkan peta gunung, lokasi perangkat, alamat, daftar gunung wilayah, dan kartu Siaga erupsi. Pada web, `_buildLocationDetails` memasang `SiagaMapCard`, sedangkan `_legacyLocationDetails` tidak dipanggil. `_InteractiveMap` menerima `osmFeatures: const []` dan `route: null`. Pada mobile, `build` memasang `SiagaMapCard`; `_findLocation` tidak memanggil pemuatan OSM atau perhitungan rute. Menghidupkan panel lama hanya untuk meluluskan tes akan mengubah fitur/desain yang diminta dipertahankan.

Nomor berikut mengikuti urutan SKIP pada source awal. Status PASS di bawah berasal dari eksekusi tes peta terfokus; hasil seluruh suite tersedia di [TEST_RESULTS.md](TEST_RESULTS.md).

| ID | Kasus awal | Temuan dan tindakan | Hasil |
| --- | --- | --- | --- |
| 01 | route is requested only after explicit selection and leaves location unchanged | Pemilih tujuan, dialog persetujuan, ringkasan dan polyline rute milik UI lama tidak dipasang. Assertion asli dipertahankan. Kontrak routing tetap diuji API/repository. | SKIP |
| 02 | location plus route consent calculates one nearby Point automatically | Lokasi sekarang menjalankan Siaga; tidak menjalankan rute otomatis. Memulihkan perilaku lama mengubah fitur. | SKIP |
| 03 | route coordinate sharing can be cancelled without a request | Tombol kalkulasi dan dialog pembatalan lama tidak dapat dicapai dari halaman aktif. | SKIP |
| 04 | polygon reference has no route action and sends no request | Pemilih Polygon lama tidak dipasang. Parser geometri dan penolakan tujuan routing tetap diuji pada suite lain. | SKIP |
| 05 | opens limited OSM references from the map page | Tombol `open-osm-evacuation-references` hanya terdapat di `_legacyLocationDetails`. | SKIP |
| 06 | requests geolocation only on tap and shows the actual fix | Kasus ini juga mengharuskan pemuatan OSM dan teks referensi lama sesudah GPS; itu bertentangan dengan alur Siaga. Seluruh assertion dipertahankan. Ditambah tes aktif khusus lokasi eksplisit, koordinat/marker, serta nol request OSM. | SKIP |
| 07 | refresh uses the latest device fix and recenters the map | Masih sesuai implementasi; SKIP dilepas, seluruh assertion dipertahankan. | PASS |
| 08 | late area lookup cannot overwrite area for a refreshed location | Masih sesuai pengamanan generation; SKIP dilepas tanpa mengubah assertion. | PASS |
| 09 | partial address omits every unavailable address row | Masih sesuai kartu alamat; SKIP dilepas tanpa mengubah assertion. | PASS |
| 10 | address retry does not request device location again | Tombol retry alamat masih tersedia; SKIP dilepas tanpa mengubah assertion. | PASS |
| 11 | stalled address lookup reaches an error state | Timeout alamat masih berlaku; SKIP dilepas tanpa mengubah assertion. | PASS |
| 12 | stalled hazard analysis reaches an error state | Tes lama mengamati label Tsunami. Kini memeriksa `SiagaMapCard.loading` lalu judul unknown setelah 40 detik. Menemukan timeout hilang di alur Siaga baru: ditambahkan pada web/mobile. Waktu virtual dipompa terbatas agar animasi loading tidak membuat `pumpAndSettle` macet. | PASS |
| 13 | OSM references load after location and can be retried | Retry dan marker OSM tidak dipasang pada halaman aktif. Kasus lama tetap utuh. | SKIP |
| 14 | refresh keeps the selected location visible on the map | Masih sesuai marker dan pusat peta; SKIP dilepas tanpa mengubah assertion. | PASS |
| 15 | permission denied keeps initial map visible and explains why | Masih sesuai alur izin; SKIP dilepas tanpa mengubah assertion. | PASS |
| 16 | rejects invalid coordinates and handles timeout | Masih sesuai validasi BrowserLocation; SKIP dilepas tanpa mengubah assertion. | PASS |
| 17 | map and details fit phone, tablet, and desktop widths | Label panel empat bahaya diganti pemeriksaan tepat satu `SiagaMapCard`. Tetap memeriksa FlutterMap dan nihil exception pada 320, 390, 768, 1280 piksel. | PASS |
| 18 | province scoped volcano card opens selected API record | Masih sesuai daftar gunung; semua assertion identitas, filter wilayah dan jarak dipertahankan. | PASS |
| 19 | reverse geocoding runs automatically after location is found | Masih sesuai alamat dan atribusi; SKIP dilepas tanpa mengubah assertion. | PASS |
| 20 | hazard analysis is explicit and displays BIG matches and limits | Memerlukan panel detail BIG/InaRISK empat bahaya dan nilai raster yang kini tidak dipasang. Parser/layanan tetap diuji, tetapi itu tidak dianggap PASS untuk UI lama. | SKIP |
| 21 | location refresh requests fresh data without moving map camera | Kamera, koordinat dan akurasi tetap diperiksa. Jumlah analisis diubah dari satu ke tepat dua: alur saat ini menganalisis ulang setiap refresh eksplisit, termasuk titik sama. | PASS |
| 22 | request failure remains neutral and can be retried | Memerlukan tombol retry empat bahaya, exception mentah dan empat kartu lama. Dipertahankan; ditambah tes Siaga aktual: unknown pada 503, detail internal tersembunyi, refresh berhasil, koordinat tetap. | SKIP |
| 23 | location card remains readable at larger text scale | Menemukan overflow 8,4 piksel di Row legenda pada 360 piksel/teks 170%. Teks legenda kini Flexible agar membungkus; warna, isi dan skala tidak diubah. Assertion nihil exception dipertahankan. | PASS |
| 24 | analysis response for an old location is discarded | Generation race masih relevan. Memeriksa loading dan assessment Siaga, hasil lama tidak tampil, hasil baru tepat setelah respons selesai. Pengamatan label Tsunami lama diselaraskan dengan kartu yang benar-benar dipasang. | PASS |
| 25 | approved location plus route calculates one Laravel route (mobile) | `_findLocation` mobile tidak memanggil loadOsm/route. Assertion satu request rute dan ringkasan 1,50 km tidak mungkin terpenuhi pada alur aktif. Dipertahankan; dua tes baru memeriksa kegagalan/timeout Siaga, lokasi tetap, serta nol OSM/rute. | SKIP |

Sembilan kasus web berstatus SKIP menyebut `QA-MAP-xx` pada source; mobile menyebut `QA-MAP-25`. Tes aktif tambahan tidak menggantikan status SKIP ini menjadi PASS. Mengaktifkan kesepuluh kasus memerlukan keputusan produk untuk mengembalikan fitur lama atau revisi spesifikasi kasus; keduanya di luar finalisasi QA tanpa perubahan fitur.

## Bukti dan batas

- `qa-results/map-enabled.txt`: 24 PASS, 9 SKIP pada file map web, termasuk dua tes Siaga baru.
- Perbandingan nama kasus memastikan seluruh 31 kasus widget map web awal tetap ada; tidak ada nama kasus awal yang hilang.
- `qa-results/mobile-map.txt`: 8 PASS, 1 SKIP, termasuk dua tes kegagalan/timeout baru.
- `qa-results/map-overflow.txt`: diagnosis sebelum perbaikan menunjuk Row `EruptionLevelLegend`; suite sesudah perbaikan tetap memeriksa nihil exception.
- QA-E10 Playwright mengaborsi tile OSM dan memalsukan HTTP 503 layanan peta; memeriksa koordinat aktual dari geolocation browser yang disimulasikan, pesan unknown, refresh, dan navigasi. Ini tidak membuktikan ketersediaan OSM/BIG/GPS fisik.
- Fixture/fake sengaja menghindari layanan eksternal berubah-ubah dan tidak menyatakan lokasi aman atau rute terverifikasi.
