# Cuaca hibrida RANAH — Open-Meteo, GPS, dan BMKG

Web dan Android memakai satu layanan bersama di `packages/ranah_accessibility/lib/src/ranah_weather.dart`.

## Urutan lokasi

1. Titik simulasi `RanahSimulationController` saat Mode Simulasi aktif (label `SIMULASI`).
2. Tempat yang dipilih pengguna lewat pencarian atau GPS di pemilih cuaca.
3. GPS/peramban perangkat, lalu reverse geocode Nominatim.
4. Tempat terakhir yang tersimpan di SharedPreferences.
5. Label jujur `Padang, Sumatera Barat (perkiraan awal)` bila GPS ditolak dan tidak ada simpanan.

Pemilih yang sama dipakai Web dan Android (`weather_place_picker.dart`): tombol `Gunakan Lokasi Saat Ini (GPS)` dan pencarian Open-Meteo Geocoding (`count=6`, `language=id`).

## Open-Meteo

`https://api.open-meteo.com/v1/forecast` dipanggil langsung dari Flutter, tanpa kunci API.

- `current`: `temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,rain,showers,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,surface_pressure,dew_point_2m,uv_index` (tiga field terakhir nullable untuk kartu `Detail Atmosfer & Lokasi` di Web)
- `hourly`: `temperature_2m,relative_humidity_2m,precipitation_probability,precipitation,rain,showers,weather_code,wind_speed_10m,is_day`
- `daily`: `weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max`
- `timezone=auto`, `forecast_days=7`

Cache disimpan di memori dan SharedPreferences per kira-kira 2 km (`lat*50`, `lon*50`), berlaku 10 menit, dan dipaksa segar saat titik bergeser, jam berganti, atau pengguna menekan muat ulang. Bila permintaan gagal, cache ditandai `data tersimpan`; bila tidak ada cache, RANAH kembali ke prakiraan BMKG.

Waktu `timezone=auto` dibaca sebagai jam dinding tanpa penambahan offset kedua. Slot jam yang cocok dengan `current` memakai nilai `current` dan diberi tanda `Sekarang`, sehingga hero, Beranda, langit, dan slot pertama tidak bertentangan. Kode WMO dipetakan ke `Cerah`, `Cerah Berawan`, `Berawan`, `Kabut`, `Gerimis`, `Hujan Ringan`, `Hujan Sedang`, `Hujan Lebat`, `Hujan Beku`, dan `Hujan Petir`. Hujan terukur pada kode cerah/berawan dinaikkan menjadi `Hujan Ringan` atau `Hujan Sedang`.

`is_day` mengatur matahari/bintang dan bulan di `RanahLivingWeatherSky` serta `RanahWeatherIcon`.

## Tampilan

- Beranda Android: kartu kaca dengan langit hidup, ikon, suhu, kelembapan, angin, peluang hujan, dan tujuh kapsul harian. Tinggi isian hujan mengikuti peluang hujan.
- Beranda Web: strip cuaca horizontal dengan telemetri jam aktif dan blok `Besok`.
- Halaman Cuaca Android: langit penuh, pemilih hari 7 hari, dan 24 slot jam. Hari ini mulai dari jam aktif; hari berikutnya 00:00–23:00.
- Halaman Cuaca Web: dua kolom asimetris (42/58) mulai 1024 px. Kiri: kartu hero langit + grid telemetri 2×3, kartu `Peringatan Dini Cuaca · BMKG` (aktif atau status tenang), kartu `Detail Atmosfer & Lokasi`, lalu atribusi. Kanan: kartu `7 Hari · Prakiraan Harian` dan kartu `Per jam · <hari> (24 jam)`. Kartu hari memakai tinggi intrinsik tanpa batas tetap, dan tujuh hari ditampilkan sejajar saat lebar kolom cukup; jika sempit atau teks >115% menjadi strip gulir. Label jam `Sekarang`/`13:00` satu baris.

Atribusi selalu terlihat: `Prakiraan: Open-Meteo · Peringatan Dini: BMKG`. Saat memakai fallback BMKG, teks menjadi `Sumber: BMKG`. Peringatan BMKG tetap berasal dari `/notifikasi` Laravel.

## Uji manual

1. Buka Beranda tanpa Mode Simulasi; pastikan lokasi bukan `Pasar Ambacang` dan jam aktif sama dengan slot pertama halaman Cuaca.
2. Aktifkan Mode Simulasi; Beranda dan Cuaca harus memakai titik KRB Marapi berlabel `SIMULASI`, lalu kembali ke GPS setelah `Akhiri`.
3. Pilih lokasi lewat pencarian dan GPS; pastikan pilihan bertahan setelah berpindah halaman.
4. Matikan jaringan; pastikan data tersimpan ditandai, bukan angka palsu.
5. Periksa tema terang/gelap, teks 150%, zoom Web 200%, dan peringatan BMKG.
