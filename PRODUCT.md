# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users
Warga Indonesia, termasuk lansia dan pengguna awam, yang membuka RANAH saat ada ancaman gunung api, gempa, atau evakuasi. Mereka butuh jawaban cepat: apakah saya di zona bahaya, ke mana harus pergi, siapa yang dihubungi. Sumber: brief pengguna (Dec 2026) dan QA UI sebelumnya.

## Product Purpose
Aplikasi informasi bencana dan evakuasi: menampilkan status gunung api, peta KRB, berita resmi, kontak darurat, dan panduan mitigasi. Sukses berarti pengguna paham kondisinya dalam hitungan detik tanpa istilah teknis.

## Positioning
Menerjemahkan data resmi BIG/MAGMA/PVMBG menjadi kalimat biasa yang bisa dipakai orang awam, dengan status gunung dan peta sebagai bukti, bukan grafik kepadatan data.

## Operating Context
Dipakai di ponsel saat panik, sinyal lemah, dan sering satu tangan. Desktop dipakai petugas/relawan dan warga yang mencari detail. Data berasal dari Laravel API (ranah-api) dan layer referensi OpenStreetMap/BIG.

## Capabilities and Constraints
Fitur yang harus tetap ada: beranda berita, peta interaktif + temukan lokasi saya, peta & KRB gunung, laporan aktivitas gunung, berita + detail, notifikasi gempa, kontak darurat + panggilan suara, panduan mitigasi, pengaturan teks besar, navigasi suara, login admin (layanan autentikasi belum terhubung). Flutter web, satu basis kode dengan ranah_mobile. Bahasa Indonesia. Tidak ada data contoh yang dipalsukan sebagai data resmi.

## Brand Commitments
Nama RANAH dan logo `assets/images/brand_mark.png` dipertahankan. Tema biru gelap + aksen cyan dipertahankan sebagai identitas. Warna status gunung (Level I–IV) bermakna dan tidak boleh dipakai sebagai dekorasi.

## Evidence on Hand
Tes widget Flutter di `ranah_web/test` dan `ranah_mobile/test` menjadi kontrak perilaku. Backup pra-redesign: `backup/web-before-redesign-2026-12-07`.

## Product Principles
- Status dan tindakan sebelum penjelasan.
- Kalimat biasa, bukan istilah teknis.
- Satu aksi utama per layar.
- Data resmi selalu menyebut sumber dan waktu.
- Tidak pernah menjanjikan "aman" dari ketiadaan data.

## Accessibility & Inclusion
Target sentuh minimal 48px, teks besar yang bisa diperbesar pengguna, kontras teks minimal 4.5:1, dukungan pembaca layar dan navigasi suara, animasi dihormati saat `prefers-reduced-motion`.
