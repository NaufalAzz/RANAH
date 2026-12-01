# Audit RenderFlex RANAH Web

Tanggal pemeriksaan: 30 November 2026. Lingkup: `ranah_web`.

## Temuan

`ranah_app.dart` dibaca seluruhnya, termasuk parent `Scaffold → LayoutBuilder → Stack` dan child `Column` sekitar baris 346. `Stack` meneruskan batas ukuran parent kepada child non-positioned. Tidak ditemukan pembagian ukuran viewport atau transform layout yang menghasilkan angka 1,7 di jalur ini. Animasi perpindahan halaman memakai translasi saat painting, bukan pengecilan constraints.

Pada lebar di bawah 600, shell mempertahankan header 72 piksel dan navigasi bawah 68 piksel. Keduanya membutuhkan 140 piksel sebelum area konten mendapat ruang. Bila canvas masuk hanya 1,67 piksel tinggi, overflow adalah `140 − 1,67 = 138,33` piksel, sesuai laporan Flutter yang membulatkannya menjadi 138. `Expanded` pada konten tidak dapat mengecilkan kedua komponen tetap tersebut.

Tes sebelum perbaikan mereproduksi overflow 138 dengan ukuran surface fisik `2 × 2` dan device pixel ratio `1,2`: ukuran logisnya `1,6667 × 1,6667`. Ini membuktikan mekanisme propagasi constraints kecil, tetapi bukan pengukuran DPR atau surface pada kejadian asli pengguna. Pengguna mengonfirmasi kejadian saat pembukaan awal atau hot restart. Penyebab internal Chrome/engine mengirim ukuran sementara tersebut belum direkam langsung.

## Perbaikan

- `lib/widgets/ranah_viewport.dart`: mempertahankan ukuran layout terakhir ketika surface tidak cukup untuk header/navigasi dan satu target interaksi standar Flutter. Saat startup belum memiliki ukuran terakhir, menggunakan ukuran display logis dari Flutter jika valid. Bila viewport dan display sama-sama belum valid, pemasangan subtree aplikasi menunggu metrik valid pertama. Sesudah terpasang, subtree tetap terpasang selama resize; state dipertahankan. Begitu viewport normal tersedia, ukuran sebenarnya kembali dipakai.
- `lib/main.dart`: memasang penanganan viewport di builder aplikasi, sebelum navigator dan overlay. `MediaQuery.size` diselaraskan dengan canvas layout agar breakpoint header, shell, dan kontrol ukuran teks tetap konsisten.
- `lib/widgets/ranah_header.dart`: mengekspos tinggi header/navigasi yang sudah ada sebagai konstanta bersama; nilai dan desain tetap sama.
- `test/ranah_viewport_test.dart`: regresi surface runtuh, startup tanpa ukuran terakhir, pemulihan resize dan interaksi navigasi, serta lima ukuran viewport yang diminta.

`OverflowBox` memberikan canvas layout dengan ukuran yang valid selama surface runtuh. Tidak ada clipping baru, penghapusan komponen, penggantian konten, atau scrolling seluruh halaman. Viewport yang sengaja dipertahankan pada ukuran ekstrem kecil memakai canvas terakhir/display; seluruh antarmuka memang tidak mungkin terlihat sekaligus dalam jendela 2 piksel. Perilaku ini ditujukan untuk menjaga layout selama startup/restart dan pemulihan ukuran.

Pemeriksaan Chrome menemukan bahwa pada startup ekstrem `2 × 2`, display juga bisa dilaporkan `2 × 2`. Fallback display saja belum cukup dan masih menghasilkan overflow 138. Karena itu fallback divalidasi dengan aturan yang sama; aplikasi tidak diberi canvas fiktif saat belum ada metrik yang dapat dipakai. Regresi widget tambahan mencakup kondisi tersebut.

## Bukti pengujian

Log dan screenshot audit disimpan lokal di `build/render-audit/` (direktori build diabaikan Git).

- `flutter analyze --no-pub`: **No issues found**, exit 0 (`analyze-final.txt`).
- Regresi layout: **8 PASS** dalam suite final, mencakup lima viewport normal dan tiga skenario startup/resize. Sebelum perbaikan, regresi surface runtuh gagal dengan overflow **138 piksel**.
- `flutter test --no-pub --concurrency=1 --reporter json`: **135 kasus**, terdiri dari **126 PASS, 9 SKIP, 0 FAIL**, exit 0 (`tests-final.jsonl`). Sembilan SKIP merupakan tes lama; tidak diubah atau dihitung sebagai PASS.
- Percobaan pertama suite lengkap berhenti karena Dart gagal membuat thread (`Could not start thread DartWorker`). Pengulangan di atas dijalankan tanpa kompilasi web/browser bersamaan dan selesai normal.

## Pemeriksaan browser final

Build final `flutter build web --debug --no-pub --no-wasm-dry-run` **berhasil**, exit 0 (`build-web-final.txt`). Assertion debug tetap aktif. Flag `--no-wasm-dry-run` hanya meniadakan pemeriksaan kompilasi tambahan untuk audit ini; sumber dan konfigurasi aplikasi tidak diubah. Percobaan build tanpa flag tersebut gagal karena kehabisan memori/thread.

Chrome **158.0.8127.37**, headless melalui Playwright, memakai SwiftShader dan CanvasKit dari build lokal. Build dilayani server statis lokal, tanpa server backend atau database. Skrip `browser-after.mjs` selesai dengan exit 0, memeriksa ukuran canvas, lebar dokumen, perubahan canvas ketika scrolling, serta memastikan daftar error konsol/page kosong. Log final: `browser-final.log`; metrik: `browser-after.json`.

| Viewport | Canvas terukur | Pemeriksaan screenshot |
| --- | --- | --- |
| 1440 × 900 | 1440 × 900 | Tidak ditemukan overflow atau penumpukan tak disengaja |
| 1366 × 768 | 1366 × 768 | Tidak ditemukan overflow atau penumpukan tak disengaja |
| 1280 × 720 | 1280 × 720 | Tidak ditemukan overflow; konten bawah dapat dicapai dengan scrolling |
| 1024 × 768 | 1024 × 768 | Tidak ditemukan overflow atau penumpukan tak disengaja |
| 768 × 1024 | 768 × 1024 | Tidak ditemukan overflow atau penumpukan tak disengaja |

Seluruh screenshot `after-<lebar>x<tinggi>.png` diperiksa secara visual. Pengujian tambahan:

- Mouse wheel pada 1280 × 720 membawa bagian Berita Terbaru ke dalam viewport; header tetap di atas (`after-scroll-1280x720.png`).
- Resize halaman yang sudah terpasang menjadi 2 × 2 lalu kembali ke 1280 × 720, dilanjutkan membuka Menu: berhasil (`after-resize-menu.png`).
- Membuka halaman baru langsung pada 2 × 2, menunggu lima detik, lalu kembali ke 1366 × 768: halaman tampil normal, tanpa error (`after-cold-start-restored.png`).
- Error konsol/page pada seluruh rangkaian final: **0**; tidak ada RenderFlex overflow.

## Batas verifikasi

Percobaan awal `flutter run -d chrome` gagal pada kompilasi shader GPU; percobaan berikutnya mengalami timeout/pemuatan WebAssembly terputus. Verifikasi visual yang berhasil adalah Chrome headless dengan rendering perangkat lunak pada build debug final, bukan pemeriksaan manual Chrome dengan GPU fisik. Hot restart melalui terminal Flutter pada konfigurasi GPU asli belum berhasil diverifikasi; tes mencakup startup baru dan perubahan metrik runtime.

Pemicu internal Chrome/engine untuk ukuran 1,7 pada kejadian asli belum direkam. Mekanisme kegagalan dan penanganannya sudah direproduksi melalui widget test dan browser. Backend/layanan eksternal tidak divalidasi: halaman Home diuji dalam keadaan berita gagal dimuat karena `RANAH_API_BASE_URL` tidak disetel. Tidak ditemukan masalah rendering tersisa pada skenario yang diperiksa.
