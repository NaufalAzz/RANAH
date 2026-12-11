# Skenario pengujian

## Regresi STT Android, 6 Desember 2026

Source: `packages/ranah_accessibility/test/device_voice_engine_test.dart`. SDK dan channel Android memakai fake; ucapan nyata memakai checklist [ANDROID_STT_FIX](../voice/ANDROID_STT_FIX.md).

| Skenario | Expected result |
| --- | --- |
| `id-ID`, `id_ID`, `id`, `in-ID`, `in_ID`, `in`, kapitalisasi/script; preferensi wilayah | Kirim tag aktual Indonesia; jangan salah menerima `identity`, `ind-ID`, `en-ID`, `idX`, `id--ID` |
| Daftar kosong/tidak lengkap, enumerasi gagal/timeout | Satu percobaan eksplisit `id-ID`; tidak mengganti ke bahasa Inggris atau menyimpulkan unsupported |
| Init gagal, izin ditolak, layanan hilang, listen gagal, kode error SDK | Kategori dan pesan sesuai sebab; bahasa unavailable terpisah dari unsupported |
| Retry, init/startup timeout, batal saat daftar masih dimuat | Batas waktu bekerja; pembatalan mencegah mikrofon terlambat; retry memakai sesi baru |
| Pemulihan izin dan pengaturan tidak tersedia | Tombol Coba lagi/pengaturan berfungsi; membuka pengaturan tidak memulai mikrofon lain; diuji pada 390px dan teks 200% |
| Diagnostik debug | Tidak memuat label locale, transkrip, nama, nomor atau payload kode error tidak dikenal |

## Privasi kontak tambahan

`packages/ranah_accessibility/test/contact_privacy_test.dart` menambahkan 22 kasus: isolasi/persistensi container, penghapusan atomik dan kegagalan tulis, autentikasi batal/gagal, kunci/buka/dua menit, akses resmi, pencarian/editor/dialog telepon lama, suara terkunci, error tanpa payload, dan migrasi readback/pembersihan terputus. UI penghapusan juga diuji pada lebar 390 dengan teks 200% dan reduced motion. Seluruh adapter perangkat/telepon adalah fake.

`QA-P01` pada Chromium desktop dan Pixel 7 emulasi membuat fixture kontak, membuka ulang profil sama, memeriksa profil lain kosong, serta mengamati request/console/pageerror agar tidak memuat fixture. `QA-P02` menguji pintasan ke Menu, pembatalan penghapusan, konfirmasi penghapusan dan kontak resmi yang tetap ada. Tidak menyatakan semua kemungkinan jalur API/log bebas kebocoran. Hasil aktual mengikuti runner; tidak mengurangi assertion kasus lama.

Hasil aktual per test berada pada `TEST_RESULTS.md`, dibangkitkan dari runner. Tabel ini mendefinisikan input dan expected result, bukan mencatat PASS sebelum eksekusi. `QA-E01` sampai `QA-E06` juga merupakan awalan nama test Playwright.

| ID | Fitur / jenis | Skenario dan input | Expected result | Bukti actual / status |
| --- | --- | --- | --- | --- |
| QA-P01 | Pengaduan / positif | Nama, 12 digit telepon, Banjir, lokasi, deskripsi, persetujuan benar | HTTP 201, record ada, ID/waktu server, identitas tidak dikembalikan | PHPUnit PengaduanApiTest; hasil runner |
| QA-P02 | Pengaduan / required | Payload kosong, spasi saja, persetujuan false | 422, field errors Indonesia, tidak ada record | PengaduanApiTest + PengaduanValidationTest |
| QA-P03 | Pengaduan / format | `abc08123456789`, `0812+3456789`, `+().-`, 7 digit, array sebagai telepon | Ditolak frontend/API, tanpa penyimpanan | Shared validator + PengaduanValidationTest |
| QA-P04 | Pengaduan / boundary | Nama 150/151, lokasi 255/256, deskripsi 9/10/10000/10001, Unicode | Batas inklusif diterima, di luar batas ditolak | Shared validator + PengaduanValidationTest |
| QA-P05 | Koordinat / negatif | Latitude saja, longitude saja, 91/-181, nonangka | 422, pasangan/rentang dijelaskan, tidak ada record | PengaduanValidationTest + PengaduanApiTest |
| QA-P06 | Koordinat / boundary | Latitude -90 dan longitude 180 | Disimpan sesuai input | PengaduanValidationTest |
| QA-P07 | Upload / positif | Foto JPG valid | File privat ada dan metadata terhubung pada record | PengaduanApiTest |
| QA-P08 | Upload / negatif | PDF, 4 foto, foto 5121 KB | 422, file/record tidak dibuat | PengaduanApiTest + PengaduanValidationTest |
| QA-P09 | Transaksi / gagal | Exception saat insert setelah foto tersimpan | 500 aman, record dan file sementara tidak tersisa; retry dapat berhasil | PengaduanValidationTest |
| QA-P10 | Retry / positif | Dua request berisi kunci dan payload/foto sama | Kuitansi sama; tepat satu record dan satu foto | PengaduanValidationTest |
| QA-P11 | Retry / konflik | Kunci sama, deskripsi berubah | HTTP 409, record awal tidak berubah | PengaduanValidationTest |
| QA-P12 | Retry / frontend | 503 lalu 201 dengan data sama, kirim lagi setelah sukses | Dua pertama memakai kunci sama, setelah sukses kunci baru | complaint_repository_test + complaint_api_test |
| QA-P13 | Privasi / unauthorized | GET pengaduan, DELETE /pengaduan/id, GET /user tanpa token | Tidak membuka data, tidak menghapus data, user 401 | PengaduanApiTest + PengaduanValidationTest |
| QA-P14 | Keamanan input | Kirim ID/status/waktu penerimaan sendiri | Server tidak menerima perubahan field milik server | PengaduanValidationTest |
| QA-P15 | Batas frekuensi | Enam POST dalam semenit/IP | Lima diterima, keenam 429 | PengaduanApiTest |
| QA-F01 | Form / negatif | Submit gagal 422/500/timeout/respons rusak | Tidak ada sukses palsu; isian terpelihara; field errors tersedia | Tes formulir/repository kedua aplikasi |
| QA-F02 | Form / proses | Submit saat request atau pemilih foto berjalan | Request tidak berulang; kontrol kirim dinonaktifkan | Tes formulir + QA-E05 |
| QA-T01 | Tooltip / desktop | Hover ikon lalu klik | Petunjuk muncul, aksi asli tetap bekerja | ranah_tooltip_test |
| QA-T02 | Tooltip / keyboard | Fokus via keyboard lalu Escape | Petunjuk tampil lalu hilang; tooltip IconButton lama ikut bekerja | ranah_tooltip_test |
| QA-T03 | Tooltip / mobile | Tekan lama pada layar 320×640 | Petunjuk muncul, tidak ada exception layout | ranah_tooltip_test |
| QA-B01 | Berita / publikasi | Draft, tanggal mendatang, kedaluwarsa, ID hilang | Tidak tampil sebagai berita aktif; detail 404 sesuai kontrak | BeritaApiTest + BmkgInformationTest |
| QA-B02 | Berita / gambar | Gambar fake lokal, MIME/path tidak aman, host LAN | Stream gambar sah dengan CORS; path/MIME tak sah ditolak; URL mengikuti host API | BeritaApiTest |
| QA-B03 | Berita / filter | Kata kunci, kategori, wilayah, rentang tanggal, hasil kosong | Hanya item sesuai filter; keadaan kosong jelas | news_filters_test + tes news web/mobile |
| QA-N01 | Notifikasi / waktu | BMKG Sumbar baru/lama, peringatan aktif/expired/future/draft | Hanya kejadian relevan dan peringatan aktif tampil | NotificationFeedTest |
| QA-N02 | Notifikasi / sumber | Perubahan status MAGMA berulang | Record sumber tidak duplikat; feed BMKG tidak dicampur | MagmaSynchronizationTest |
| QA-M01 | Peta / lokasi | Koordinat tidak valid, izin ditolak, timeout lokasi | Error yang dapat dipulihkan, tidak membuat lokasi palsu | Tes map dan mobile_map_integration |
| QA-M02 | Peta / analisis | Respons BIG/InaRISK valid, kosong, NoData, timeout | Status hasil menjelaskan ketersediaan dan sumber | HazardSpatialAnalysisTest + InaRiskRasterAnalysisTest |
| QA-M03 | Routing / tujuan | Tujuan Point, ID hilang, polygon tanpa akses, provider gagal | Rute hanya untuk data layak; kegagalan tidak dianggap sukses | RouteSimulationApiTest + tes route repository |
| QA-M04 | Siaga / proses | Analisis gagal 503, timeout 40 detik, respons lama setelah refresh | Unknown, loading selesai, lokasi dipertahankan, hasil lama tidak menimpa lokasi baru | map_page_test + mobile_map_integration_test |
| QA-M05 | Peta / aksesibilitas | Lebar 320/390/768/1280, teks 170%, alamat parsial | Peta dan kartu Siaga tersedia, teks legenda membungkus, tidak ada overflow/exception | map_page_test |
| QA-C01 | Kontak / konfirmasi | Nomor terverifikasi dan belum terverifikasi | Konfirmasi sebelum telepon; nomor tak terverifikasi tidak ditelepon otomatis | contact_complaint_page_test + emergency_contacts_test |
| QA-G01 | Panduan / navigasi | Buka tahap mitigasi/Siaga, kembali, pilih perintah suara | Tujuan benar, tidak menghapus fitur lama | Tes widget/voice/mitigation kedua aplikasi |
| QA-O01 | Offline / regresi | Cache tersedia/kosong, API putus, data lama | Data tersimpan diberi penanda; tidak mengganti data resmi dengan contoh diam-diam | news_offline + gunung_offline + notification cache tests |
| QA-E01 | Browser / navigasi & tooltip | Buka Berita, fokus ukuran teks, Escape dan buka pilihan | Empty state, tooltip dan pilihan ukuran berfungsi | Chromium desktop + Pixel 7, hasil Playwright |
| QA-E02 | Browser / validasi | Form kosong lalu telepon berhuruf | Error terlihat; jumlah POST pengaduan tetap nol | Chromium desktop + Pixel 7 |
| QA-E03 | Browser / integrasi nyata | Form valid tanpa/lalu dengan persetujuan | Cegah kirim tanpa persetujuan; Laravel memberi 201 dan referensi; form reset | Chromium desktop + Pixel 7, SQLite QA |
| QA-E04 | Browser / kegagalan | Simulasi 422 lokasi | Error dekat input, nama tetap tersimpan, tidak ada sukses | Chromium desktop + Pixel 7, route fake eksplisit |
| QA-E05 | Browser / double submit | Klik ganda, tahan respons, cek tombol dan kategori lalu lepaskan dengan 503 | Satu request; tombol/kategori disabled saat proses, tombol aktif sesudah gagal | Chromium desktop + Pixel 7, route fake eksplisit |
| QA-E06 | Browser / admin | Form kosong lalu kredensial sembarang | Validasi required, pemberitahuan autentikasi belum tersedia, tidak memberi akses | Chromium desktop + Pixel 7 |
| QA-E07 | Browser / pencarian berita | Fixture API berita, kata kunci tanpa hasil lalu `banjir` | Empty state benar, berita dan isi detail sesuai respons | Chromium desktop + Pixel 7, route fake eksplisit |
| QA-E08 | Browser / peta | Izin lokasi disimulasikan ditolak lalu buka aktivitas gunung | Pesan izin, navigasi berhasil dan empty state API | Chromium desktop + Pixel 7 |
| QA-E09 | Browser / panduan & kontak | Buka mitigasi, kembali Home, pilih kontak lalu batal | Materi tersedia, dialog konfirmasi muncul dan dapat dibatalkan | Chromium desktop + Pixel 7 |
| QA-E10 | Browser / peta gagal | Geolocation diizinkan dengan koordinat fixture, tile OSM di-abort, API peta 503, refresh lalu Home | Ada request tile yang gagal; koordinat tepat, pesan unknown, refresh dan navigasi tetap bekerja | Chromium desktop + Pixel 7, kegagalan disimulasikan |
| QA-D01 | Demo / UI Mode | Filter QA-E10, klik Run, pilih hasil lulus | 1/1 passed, Actions menampilkan langkah/trace; hash JSON/HTML suite penuh tidak berubah | Browser otomatis; ui-demo-snapshot.txt dan ui-smoke.txt |
| QA-D02 | Demo / HTML report | Buka report, pilih QA-E10 | Passed20/Failed0 tampil, detail dan Test Steps dapat dibuka | Browser otomatis; html-demo-snapshot.txt dan html-smoke.txt |

Suite lama tetap menjadi bagian regresi. Semua test memiliki assertion hasil; tidak hanya memeriksa bahwa halaman dapat dibuka. Untuk kasus E2E respons buatan, hasil tidak dianggap bukti ketersediaan layanan eksternal. Untuk login/logout dan CRUD admin sebenarnya, hasilnya belum terverifikasi karena endpoint belum tersedia.

Audit setiap 25 SKIP awal ada di [MAP_SKIP_AUDIT.md](MAP_SKIP_AUDIT.md): 15 aktif kembali dan 10 legacy tetap dilewati. Checklist kasus Android fisik A01–A21 ada di [ANDROID_MANUAL_CHECKLIST.md](ANDROID_MANUAL_CHECKLIST.md), semuanya belum dieksekusi. Cara demo dan eksekusi ada di [RUNNING_TESTS.md](RUNNING_TESTS.md).

## Tambahan suara/kontak

| ID | Input/aksi | Expected |
| --- | --- | --- |
| V01 | aktivitas gunung | Satu tujuan Aktivitas |
| V02 | bukan peta, buka berita / tidak perlu berita, buka peta | Mengikuti koreksi eksplisit |
| V03 | batalkan peta / batal | Tidak membuka tujuan; pending call dihapus |
| V04 | telepon mama (alias tersimpan) | Menampilkan nama+nomor; belum ada request dialer |
| V05 | ya telepon (parsial, lalu final) | Parsial tidak bertindak; final mengonsumsi request sekali |
| V06 | nama sama / nomor lebih dari satu | Pilihan eksplisit; tidak memilih otomatis |
| V07 | tunggu 30 detik / tutup panel / ganti nomor kontak | Konfirmasi lama tidak dapat digunakan |
| V08 | cancel/stop/TTS Future tidak selesai | Batas tunggu; tidak merekam ulang jika audio belum bisa dihentikan |
| V09 | simpan pribadi/daerah, restart, cari alias | Data lokal tersedia; tambahan tidak terverifikasi resmi |
| V10 | owner berbeda / write gagal / JSON rusak | Data terisolasi namespace; tidak menimpa data lama |
| V11 | 117, nomor rumah/HP, +62, internasional / karakter perintah | Format yang didukung dinormalisasi; URI/USSD/injeksi ditolak |
| V12 | dialer error | Nomor tampil dan dapat disalin; tidak mengklaim tersambung |
| V13 | 320px/teks 200%, reduced motion | Kontrol dapat dijangkau dan gerakan berkurang |
| QA-V01 | CRUD saat offline lalu muat ulang web, cari alias | Persist lokal tanpa upload isi kontak |
| QA-V02 | Web Speech palsu, partial/final, konfirmasi | Tepat satu URI tel yang dicegat, tanpa telepon nyata |

Assertion rinci berada pada test baru paket bersama dan tests/e2e/voice-contacts.spec.js. Hasil aktual: [VOICE_TEST_RESULTS.md](VOICE_TEST_RESULTS.md).

## Direct voice call Android

Seluruh tindakan telepon dimock. Permission/capability native nyata belum diuji pada perangkat.

| ID | Aksi | Assertion |
| --- | --- | --- |
| DC01 | Preferensi baru/nonaktif | Hanya dialer, tidak memanggil method direct |
| DC02 | Aktif/nonaktif, instance baru | Izin diminta saat aktivasi; preferensi dibaca ulang; disable tidak meminta izin |
| DC03 | Granted/denied/permanentlyDenied/unsupported | Opt-in hanya jika didukung dan granted; lainnya dialer |
| DC04 | Pribadi valid vs resmi/daerah/pendek/digit berulang | Direct hanya untuk pribadi yang memenuhi syarat |
| DC05 | Nomor resmi disalin ke pribadi dengan 0/+62/00 | Tetap tidak memakai direct |
| DC06 | Nomor USSD/invalid | Tidak ada tindakan telepon |
| DC07 | Prompt dialer lalu aktifkan, atau prompt direct lalu nonaktif/cabut izin | Tidak mempromosikan tindakan; kembali ke dialer bila tidak diizinkan |
| DC08 | Voice/tombol, partial/final, callback lama, ketuk ganda | Satu dispatch setelah konfirmasi final; mikrofon berhenti |
| DC09 | Batal/negasi/expiry/tutup/akhir sesi/nama ambigu/ubah kategori | Tidak ada direct maupun dialer; konfirmasi lama tidak berlaku |
| DC10 | Cancel audio menggantung | Batal tanpa dispatch, batas tunggu terukur oleh fake clock |
| DC11 | safeFallback vs timeout/hasil tidak dikenal/error native | Fallback dialer hanya jika aman; tidak mencoba ulang status tidak pasti |
| DC12 | Web/iOS adapter | Tanpa method Android, tetap memakai adapter dialer/tel |
| DC13 | Toggle keyboard, refresh, font 200% lebar 390, tooltip | Kontrol bekerja, status jelas, tidak overflow |

Source assertion: direct_voice_call_test.dart dan voice_contact_flow_test.dart. Tes Kotlin saat ini kompilasi native, bukan instrumentasi perangkat. Panduan kasus fisik DC-P01–DC-P20: [DEVICE_TESTING](../voice/DEVICE_TESTING.md).
