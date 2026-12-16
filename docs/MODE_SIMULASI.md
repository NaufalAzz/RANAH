# Mode Simulasi Marapi

Peta membuka sesi langsung di aplikasi. `RanahGlobalSimulationHost` berada pada builder MaterialApp, di atas Navigator kedua klien. Lapisan pill dan popup memakai `Overlay` lokal di dalam host agar `Tooltip`, `InkWell`, dan tombol Material mendapat leluhur `Overlay` tanpa menutup sentuhan di luar kartu. `RanahSimulationScope` menyediakan posisi, alamat simulasi (`Batu Palano, Kec. Sungai Pua, Kab. Agam, Sumatera Barat`), provinsi `Sumatera Barat`, dan status untuk tampilan. Berita, cuaca, peringatan aktual dan navigasi tetap memakai sumber normal. Dua item SIMULASI digabung ke daftar tampilan, bukan ditulis ke penyimpanan notifikasi. Tombol Akhiri membuang sesi tanpa mengganti tab.

## Geometri latihan (lintang, bujur)

| Titik | Koordinat |
|---|---|
| Puncak Marapi, Sumatera Barat | -0.381, 100.473 |
| Posisi awal pada jalan, di dalam poligon BIG Marapi | -0.401561, 100.407422 |
| Tujuan Bukittinggi | -0.303085, 100.370619 |
| Tujuan Padang Panjang | -0.460, 100.399 |
| Tujuan Batusangkar | -0.454, 100.596 |

Ketiga tujuan berada di luar gabungan KRB pada bundel aplikasi. Tujuan ini referensi latihan, bukan penetapan tempat kumpul oleh BPBD. OSRM `driving`, `alternatives=true`, `overview=full`, `geometries=geojson` menghasilkan kandidat jalan. Pemilihan memakai estimasi waktu terpendek setelah pemeriksaan titik awal/akhir, jarak terhadap puncak dibanding posisi awal, serta keluar tanpa masuk kembali pada sampel 25 m. Profil driving tidak menjamin semua ruas jalan besar atau masih dapat dilalui saat erupsi.

Cadangan `marapi_driving.json` berisi 296 koordinat OSRM/OSM dari posisi awal ke Bukittinggi melalui koridor Jalan Padang Panjang–Bukittinggi: 12.747,7 m, 626,1 detik pada hasil routing. Untuk asal lain yang tidak memiliki hasil jalan valid, aplikasi menampilkan keterangan tanpa menggambar garis pengganti. Di luar KRB masih mungkin terpapar abu.

## Berkas implementasi (path relatif per proyek)

- `packages/ranah_accessibility`: `lib/ranah_accessibility.dart`, `lib/src/global_simulation.dart`, `lib/src/simulation_road.dart`, `lib/src/critical_alert.dart`, `assets/geojson/marapi_driving.json`, `pubspec.yaml`, `pubspec.lock`.
- `ranah_mobile`: `lib/app/ranah_app.dart`, `lib/app/main_shell.dart`, `lib/pages/map_page.dart`, `lib/pages/home_page.dart`, `lib/pages/volcanic_activity_page.dart`, `lib/pages/gunung_report_page.dart`, `lib/pages/notifications_page.dart`, `lib/widgets/brand_header.dart`.
- `ranah_web`: `lib/main.dart`, `lib/app/ranah_app.dart`, `lib/models/gunung_data.dart`, `lib/pages/map_page.dart`, `lib/pages/volcano_report_page.dart`, `lib/pages/notifications_page.dart`, `lib/widgets/ranah_header.dart`, `test/simulation_mode_test.dart`.

## Cek manual Web dan Android

1. Di Peta, aktifkan Mode Simulasi. Pastikan satu popup, Marapi IV, OSM bisa digeser dan diperbesar. Ketuk titik lain di poligon lalu periksa asal dan tujuan rute. Periksa `Lokasi Anda` menampilkan alamat simulasi, `Siaga Erupsi` langsung Marapi Level IV dengan `Lihat panduan` aktif, dan daftar gunung sekitar berlabel `Sumatera Barat (Simulasi)`.
2. Buka Beranda, Berita, Navigasi Suara, laporan gunung, Pengaduan, dan lonceng. Pastikan dua notifikasi latihan berdampingan dengan informasi aktual; Merapi tidak berubah.
3. Ganti tema dan TT hingga 150%. Pastikan pill dan popup tidak menutupi kontrol header; periksa pembacaan layar dan reduced motion.
4. Akhiri dari halaman selain Peta. Tab tetap terbuka; kedua notifikasi latihan hilang. Kembali ke Peta, cek GPS dan status aktual. Aktifkan lagi, pastikan popup dan titik awal kembali.
