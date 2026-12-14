<?php

namespace Database\Seeders;

use App\Models\Berita;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

class CuratedDisasterNewsSeeder extends Seeder
{
    public function run(): void
    {
        $articles = [
            'langgam-sijunjung-longsor-2026-12-12' => [
                'judul' => 'Longsor menutup Jalan Lintas Sumatra di Tanjuang Gadang',
                'kategori' => 'Tanah longsor',
                'isi' => 'Langgam.id melaporkan bahwa material longsor menutup ruas Jalan Lintas Sumatra di Tanjuang Gadang, Kabupaten Sijunjung, pada 12 Desember 2026. Penutupan yang disebut dalam laporan ini menggambarkan kondisi saat berita diterbitkan.',
                'sumber' => 'Langgam.id',
                'wilayah' => 'Kabupaten Sijunjung, Sumatera Barat',
                'waktu_publikasi' => '2026-12-12T03:06:49Z',
                'url_sumber' => 'https://langgam.id/longsor-timbun-jalan-lintas-sumatra-di-tanjuang-gadang-sijunjung/',
                'gambar' => 'https://langgam.id/wp-content/uploads/2026/12/20261212_100604.jpg',
            ],
            'minangkabaunews-padang-panjang-kesiapsiagaan-2026-12-11' => [
                'judul' => 'Padang Panjang bahas kesiapsiagaan warga menghadapi bencana',
                'kategori' => 'Kesiapsiagaan',
                'isi' => 'Pemerintah Kota Padang Panjang mengadakan sosialisasi pengurangan risiko bencana. MinangkabauNews melaporkan bahwa kegiatan tersebut ditujukan untuk memperkuat kesiapsiagaan warga.',
                'sumber' => 'MinangkabauNews',
                'wilayah' => 'Kota Padang Panjang, Sumatera Barat',
                'waktu_publikasi' => '2026-12-11T20:17:31+07:00',
                'url_sumber' => 'https://minangkabaunews.com/pemko-perkuat-kesiapsiagaan-masyarakat-melalui-sosialisasi-pengurangan-risiko-bencana/',
                'gambar' => 'https://minangkabaunews.com/wp-content/uploads/2026/12/IMG-20261211-WA0186-768x513.jpg',
            ],
            'liputan6-8352766' => [
                'judul' => 'Kabupaten Solok siapkan alat berat untuk respons bencana',
                'kategori' => 'Kesiapsiagaan',
                'isi' => 'Liputan6 melaporkan bahwa Kabupaten Solok menyiapkan tiga ekskavator. Alat berat itu ditujukan untuk mendukung pemerintah daerah merespons kondisi darurat jika bencana kembali terjadi.',
                'sumber' => 'Liputan6',
                'wilayah' => 'Kabupaten Solok, Sumatera Barat',
                'waktu_publikasi' => '2026-12-11T17:17:08+07:00',
                'url_sumber' => 'https://www.liputan6.com/regional/read/8352766/tiga-ekskavator-dan-ikhtiar-kabupaten-solok-bangkit-dari-bencana',
                'gambar' => 'https://cdn0-production-images-kly.akamaized.net/VacTe60QNiazRHcB44FB_TF5lzA=/1200x675/smart/filters:quality(75):strip_icc():format(jpeg)/kly-media-production/medias/9417708/original/047449100_1796984229-WhatsApp_Image_2026-12-10_at_10.57.00_PM.jpeg',
            ],
            'rri-2967828' => [
                'judul' => 'SAR Padang pantau dampak banjir dan longsor di tiga daerah',
                'kategori' => 'Banjir dan longsor',
                'isi' => "RRI memberitakan bahwa tim SAR Padang dikerahkan ke Kota Padang, Pesisir Selatan, dan Agam setelah hujan deras memicu banjir dan longsor. Tim membantu evakuasi dan masih memantau daerah terdampak saat berita terbit.\n\nFoto: SAR Padang, melalui RRI.",
                'sumber' => 'RRI Padang',
                'wilayah' => 'Kota Padang, Kabupaten Pesisir Selatan, Kabupaten Agam, Sumatera Barat',
                'waktu_publikasi' => '2026-12-10T00:42:00+07:00',
                'url_sumber' => 'https://rri.co.id/padang/regional/2967828/sar-padang-pantau-dampak-banjir-dan-longsor-di-sumbar',
                'gambar' => 'https://rri-portal-app-assets.obs.ap-southeast-4.myhuaweicloud.com/upload/berita/image/padang/file_6b1983edaa1b36.51772029.webp',
            ],
            'sumbarkita-padang-bukik-lantiak-2026-12-09' => [
                'judul' => 'Warga Bukik Lantiak bersihkan rumah setelah banjir dan longsor',
                'kategori' => 'Banjir dan longsor',
                'isi' => 'Pada 9 Desember 2026, Sumbarkita melaporkan warga Bukik Lantiak, Kota Padang, sedang membersihkan lumpur dari rumah. Warga yang diwawancarai saat itu menyampaikan kebutuhan pangan dan tempat berlindung.',
                'sumber' => 'Sumbarkita',
                'wilayah' => 'Kota Padang, Sumatera Barat',
                'waktu_publikasi' => '2026-12-09T10:00:16Z',
                'url_sumber' => 'https://sumbarkita.id/belum-ada-tenda-pengungsian-warga-padang-bertahan-di-tengah-lumpur/',
                'gambar' => 'https://sumbarkita.id/wp-content/uploads/2026/12/WhatsApp-Image-2026-12-09-at-14.57.29.jpeg',
            ],
            'padangkita-padang-banjir-2026-12-08' => [
                'judul' => 'Tim gabungan evakuasi warga saat banjir di Kota Padang',
                'kategori' => 'Banjir',
                'isi' => "Padangkita melaporkan banjir di tujuh kecamatan Kota Padang pada 8 Desember 2026, termasuk di kawasan Jondul Rawang dan Arai Pinang. Tim BPBD dan SAR menggunakan perahu karet untuk evakuasi, sementara petugas juga membersihkan saluran air.\n\nFoto: Arie/Padangkita.com.",
                'sumber' => 'Padangkita.com',
                'wilayah' => 'Kota Padang, Sumatera Barat',
                'waktu_publikasi' => '2026-12-08T20:12:00+07:00',
                'url_sumber' => 'https://padangkita.com/jondul-rawang-hingga-arai-pinang-terendam-banjir-bpbd-kota-padang-dan-tim-sar-kerahkan-perahu-karet-evakuasi-warga/',
                'gambar' => 'https://padangkita.com/wp-content/uploads/2026/12/IMG-20261208-WA0017-scaled-e1796735424525.jpeg',
            ],
            'antara-5276749' => [
                'judul' => 'Sekda jelaskan dampak banjir bandang Padang Panjang pada November 2025',
                'kategori' => 'Banjir',
                'isi' => "ANTARA mengutip Sekda Kota Padang Panjang mengenai banjir bandang 27 November 2025. Aliran dari Sungai Aia Putiah berdampak pada kawasan Jembatan Kembar dan permukiman. Saat laporan terbit, pencarian korban dan pelayanan warga terdampak menjadi fokus penanganan.\n\nFoto: ANTARA/Fandi Yogari.",
                'sumber' => 'ANTARA',
                'wilayah' => 'Kota Padang Panjang, Sumatera Barat',
                'waktu_publikasi' => '2025-11-30T09:41:36+07:00',
                'url_sumber' => 'https://www.antaranews.com/berita/5276749/sekda-ungkap-banjir-bandang-padang-panjang-berbeda-dari-kejadian-2024',
                'gambar' => 'https://img.antaranews.com/cache/1200x800/2025/11/30/Banjir-padang-panjang.jpg',
            ],
            'kompas-18285611' => [
                'judul' => 'Kompas.com rangkum daerah terdampak banjir dan longsor Sumbar',
                'kategori' => 'Banjir dan longsor',
                'isi' => "Dalam liputan 28 November 2025, Kompas.com merangkum kabupaten dan kota yang dilaporkan terdampak banjir dan longsor di Sumatera Barat. Cakupan itu menggambarkan situasi saat laporan diterbitkan.\n\nFoto: ANTARA FOTO/Iggoy el Fitra, melalui Kompas.com.",
                'sumber' => 'Kompas.com',
                'wilayah' => 'Sumatera Barat',
                'waktu_publikasi' => '2025-11-28T11:28:56Z',
                'url_sumber' => 'https://nasional.kompas.com/read/2025/11/28/18285611/daftar-kabupaten-terdampak-banjir-longsor-di-sumbar',
                'gambar' => 'https://asset.kompas.com/crops/ZDnmlNO0XEvTgThna6wJ1S6Tr-U=/80x0:5000x3280/1200x675/filters:watermark(data/photo/2026/01/30/697c815a5f0b9.png,0,-0,1)/data/photo/2025/11/28/69294c9b8a2d6.jpg',
            ],
            'bnpb-pembaruan-2025-11-24' => [
                'judul' => 'BNPB catat banjir di Padang Pariaman dan Agam pada November 2025',
                'kategori' => 'Banjir',
                'isi' => "Dalam laporan 24 November 2025, BNPB mencatat banjir 23 November berdampak pada 21 nagari di delapan kecamatan Kabupaten Padang Pariaman. Laporan yang sama juga mencatat banjir di Kabupaten Agam pada 22 November.\n\nFoto Padang Pariaman: BPBD Kabupaten Padang Pariaman, melalui BNPB.",
                'sumber' => 'BNPB',
                'wilayah' => 'Kabupaten Padang Pariaman, Kabupaten Agam, Sumatera Barat',
                'waktu_publikasi' => '2025-11-24T11:55:00+07:00',
                'url_sumber' => 'https://www.bnpb.go.id/berita/perkembangan-situasi-dan-penanganan-bencana-di-tanah-air-24-november-2025',
                'gambar' => 'https://www.bnpb.go.id/storage/app/media/autoThumbnailBerita/WhatsApp%20Image%202025-11-24%20at%2012.15.56-3-450-896-499-1763981842.webp',
            ],
            'bnpb-pemulihan-lahar-hujan-2024-05-17' => [
                'judul' => 'BNPB bahas pemulihan setelah banjir lahar hujan di Sumatera Barat',
                'kategori' => 'Banjir dan longsor',
                'isi' => "BNPB melaporkan hasil rapat koordinasi penanganan banjir lahar hujan dan longsor di Bukittinggi pada 16 Mei 2024. Pemerintah membahas persiapan pemulihan di enam kabupaten dan kota terdampak, sementara tim gabungan masih melanjutkan pencarian dan evakuasi.\n\nFoto rapat: Bidang Komunikasi Kebencanaan BNPB/Dume Harjuti Sinaga.",
                'sumber' => 'BNPB',
                'wilayah' => 'Sumatera Barat',
                'waktu_publikasi' => '2024-05-17T02:30:00+07:00',
                'url_sumber' => 'https://www.bnpb.go.id/berita/update-banjir-lahar-hujan-dan-tanah-longsor-sumatra-barat-kepala-bnpb-dorong-percepatan-transisi-menuju-pemulihan-pascabencana',
                'gambar' => 'https://www.bnpb.go.id/storage/app/media/autoThumbnailBerita/WhatsApp%20Image%202024-05-16%20at%2022.52.33.webp',
            ],
        ];

        DB::transaction(function () use ($articles): void {
            foreach ($articles as $sourceId => $article) {
                if (Berita::query()->where('url_sumber', $article['url_sumber'])->exists()) {
                    continue;
                }

                $article['waktu_publikasi'] = Carbon::parse($article['waktu_publikasi'])->utc();

                Berita::query()->firstOrCreate(['sumber_id' => 'kurasi:'.$sourceId], $article + [
                    'jenis_konten' => 'artikel',
                    'status_publikasi' => 'published',
                ]);
            }
        });
    }
}
