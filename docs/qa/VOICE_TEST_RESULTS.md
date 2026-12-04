# QA Suara dan kontak, 4 Desember 2026

Pengembangan memakai panel Suara dan halaman kontak lama. Tidak ada panggilan nyata pada audit maupun implementasi. Semua tindakan telepon pada automated testing menggunakan mock/intersepsi `tel:`. Tidak ada perubahan database produksi.

Hasil per test dari putaran akhir tersedia pada [TEST_RESULTS.md](TEST_RESULTS.md). Kontrak dan batasan implementasi ada pada [dokumentasi Suara](../voice/README.md).

## Hasil runner

| Pemeriksaan | Lulus | Gagal | SKIP |
| --- | ---: | ---: | ---: |
| API (SQLite :memory:) | 141 | 0 | 0 |
| Paket bersama | 137 | 0 | 0 |
| Web | 137 | 0 | 9 |
| Mobile | 82 | 0 | 1 |
| Browser Chromium desktop + Pixel 7 emulasi | 24 | 0 | 0 |

Pemeriksaan ulang empat skenario suara/kontak pada build dengan koreksi kontras terakhir juga lulus (qa-results/voice-focused.log); ini pengulangan empat kasus yang sama, bukan empat test case unik tambahan. HTML/JSON regresi penuh tetap memuat 24 kasus.

Ketiga `flutter analyze --no-pub` selesai tanpa temuan. Sepuluh SKIP merupakan kasus peta lama dengan alasan yang sudah terdokumentasi; tidak ada SKIP suara baru. Build JavaScript final berhasil. Kotlin debug dialer/picker Android berhasil dikompilasi offline. iOS belum dibangun.

## Bukti dan cakupan

- `voice_intent_test.dart`: navigasi lama, frasa spesifik, koreksi, negasi, sinonim, query nama/alias, back, unknown, konfirmasi.
- `phone_number_test.dart`: nomor pendek/panjang/+62/internasional, karakter berbahaya, dan channel mock.
- `contact_repository_test.dart`: CRUD pribadi/daerah, alias, nama sama, favorit, restart penyimpanan tanpa jaringan, namespace owner, write failure, data rusak, dan penanda verifikasi palsu.
- `voice_contact_flow_test.dart`: final/partial, konfirmasi suara/manual, waktu habis, tutup panel, callback lama, perubahan nomor, kontak ambigu/tidak ada, confidence rendah, penolakan izin, timeout cancel/stop/TTS, error dialer, teks 200% pada 320px.
- `device_contact_picker_test.dart`: adapter Android/iOS dengan channel palsu, pembatalan dan platform tanpa picker. Ini tidak mengeksekusi UIKit/ContactsUI.
- `contact_management_test.dart`: validasi form, tambah/edit/hapus, alias, favorit, kontak perangkat dengan channel mock, dialog error dan salin nomor, form pada 390px/teks 200%.
- `tests/e2e/voice-contacts.spec.js`: kontak tersimpan saat jaringan offline, persist setelah pemuatan ulang, pencarian alias, tidak mengunggah isi kontak, serta jalur SDK web dengan Web Speech palsu sampai URI telepon yang dicegat. Desktop 1280×900 dan Pixel 7 emulasi browser.

Tes lama dipertahankan. Assertion kontak web diperbarui untuk daftar nasional+daerah dan konfirmasi sebelum membuka telepon. Tes mobile tidak lagi menunggu animasi mikrofon berulang selesai sebelum mengirim transkrip palsu.

Kompilasi `:app:compileDebugKotlin --offline` berhasil untuk jalur dialer/picker Android. Ini bukan pengujian HP atau keberhasilan dialer nyata. Build web release JavaScript berhasil; Wasm dry-run masih memperingatkan interop upstream flutter_tts. Font Cupertino disertakan dan di-tree-shake, tidak ada klaim ikon iOS fisik.

Kontras komponen tambahan dihitung dengan `contrast-check.py`: putih/#163F60 = 10,97:1; #8DE5EC/#0C2B45 = 10,06:1; #D1D9E2/#163F60 = 7,70:1. Ini memvalidasi pasangan warna tersebut, bukan sertifikasi seluruh aplikasi memenuhi WCAG.

## Penilaian ulang

Skor 0–100 mengevaluasi kelengkapan kode dan bukti tes, bukan persentase akurasi suara. 100 memerlukan validasi platform nyata yang belum tersedia.

| Aspek | Audit sebelumnya | Setelah implementasi | Batas bukti |
| --- | ---: | ---: | --- |
| Integrasi STT | 80 | 85 | Locale/status/confidence; browser memakai layanan palsu |
| Integrasi TTS | 75 | 80 | Timeout dan urutan capture; pelafalan belum diuji |
| Pemrosesan perintah | 65 | 85 | Intent bertipe dan regresi teks; berbasis aturan |
| Variasi Indonesia | 45 | 75 | Sinonim/koreksi/negasi teruji; bukan bahasa bebas |
| Navigasi langsung | 80 | 85 | Tujuan lama dan back; fisik belum diuji |
| Kontak darurat melalui suara | 30 | 80 | Repository dan target eksplisit; data nomor tidak diverifikasi ulang |
| Pencarian kontak melalui suara | 0 | 85 | Nama/alias/ambiguitas teruji dengan transkrip palsu |
| Panggilan melalui suara | 0 | 80 | Meminta dialer setelah konfirmasi; bukan panggilan tersambung |
| Konfirmasi/pembatalan suara | 0 | 85 | Target-bound, 30 detik, sekali konsumsi |
| Offline suara | 30 | 40 | Kontak/parser lokal; STT/TTS offline belum terverifikasi |
| Kesetaraan web/mobile | 65 | 80 | Domain bersama; picker iOS tersedia di source, belum dibangun/diuji |
| Keamanan/privasi | 75 | 80 | Tidak ada upload; storage lokal tidak terenkripsi |
| Aksesibilitas/tooltip | 75 | 80 | Reflow, reduced motion, semantics; TalkBack/VoiceOver belum diuji |
| Validasi | 50 | 85 | Nomor, form dan trust metadata; bukan verifikasi nomor aktif |
| Error handling | 70 | 85 | Batas tunggu audio dan fallback; handler OS nyata belum diuji |
| Kualitas source | 75 | 80 | Model/repository/adapter bersama; DTO bawaan kedua app masih terpisah |
| Automated testing | 70 | 85 | Unit/widget/regresi/browser mock; tanpa korpus audio/perangkat fisik |

| Pengembangan | Kesiapan saat audit | Implementasi sekarang |
| --- | ---: | ---: |
| Kontak pribadi | 25 | 85 |
| Tambahan bantuan daerah | 35 | 85 |
| Alias/nama panggilan | 20 | 85 |
| Pencarian kontak suara | 25 | 85 |
| Pembukaan dialer suara | 30 | 80 |
| Konfirmasi/pembatalan suara | 20 | 85 |

Angka tersebut mengevaluasi fondasi/implementasi teruji dengan mock, tidak menilai koneksi telepon aktual.

## Belum terverifikasi

STT/TTS Indonesia nyata; offline recognition/voice pack; noise/dialek; latensi median/p95; WER/CER; Android contact picker dan dialer pada HP; iOS build/picker/dialer nyata; pembaca layar perangkat; GitHub Actions remote; keberadaan/keaktifan nomor resmi. Tidak melakukan panggilan sungguhan untuk menguji nomor darurat.

Untuk benchmark berikutnya gunakan audio berizin dengan transkrip dan intent/target rujukan. Pisahkan WER/CER, keberhasilan intent, pemilihan kontak, salah tujuan, median/p95 tiap tahap, serta keberhasilan konfirmasi/pembatalan. Intersepsi dialer wajib tetap aktif; jangan memakai nomor darurat untuk panggilan uji.
