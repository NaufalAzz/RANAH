<?php

namespace Tests\Feature;

use App\Models\Berita;
use Database\Seeders\CuratedDisasterNewsSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class BeritaApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow('2026-10-23 12:00:00');
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        parent::tearDown();
    }

    public function test_index_returns_published_dated_news_in_publication_order(): void
    {
        $older = $this->createBerita([
            'judul' => 'Berita lama',
            'waktu_publikasi' => '2026-10-20 09:00:00',
        ]);
        $newer = $this->createBerita([
            'judul' => 'Berita baru',
            'waktu_publikasi' => '2026-10-22 09:00:00',
        ]);
        $this->createBerita([
            'judul' => 'Draft',
            'status_publikasi' => 'draft',
        ]);
        $this->createBerita([
            'judul' => 'Belum bertanggal',
            'waktu_publikasi' => null,
        ]);
        $this->createBerita([
            'judul' => 'Terjadwal',
            'waktu_publikasi' => '2026-10-24 09:00:00',
        ]);

        $this->getJson('/api/berita')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [[
                    'id', 'judul', 'kategori', 'isi', 'gambar', 'sumber',
                    'waktu_publikasi',
                ]],
            ])
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.id', $newer->id)
            ->assertJsonPath('data.1.id', $older->id);
    }

    public function test_index_returns_empty_list_when_no_news_is_published(): void
    {
        $this->createBerita(['status_publikasi' => 'draft']);

        $this->getJson('/api/berita')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data', []);
    }

    public function test_curated_news_is_public_with_original_dates_and_can_be_seeded_again(): void
    {
        Carbon::setTestNow('2026-12-13 00:00:00');
        $this->seed(CuratedDisasterNewsSeeder::class);

        $edited = Berita::query()->where('sumber_id', 'kurasi:rri-2967828')->firstOrFail();
        $edited->update(['judul' => 'Judul hasil penyuntingan']);
        $this->seed(CuratedDisasterNewsSeeder::class);

        $response = $this->getJson('/api/berita')
            ->assertOk()
            ->assertJsonCount(10, 'data')
            ->assertJsonPath('data.0.sumber', 'Langgam.id')
            ->assertJsonPath('data.9.sumber', 'BNPB')
            ->assertJsonPath('data.9.waktu_publikasi', '2024-05-16T19:30:00.000000Z');

        foreach ($response->json('data') as $article) {
            self::assertSame('artikel', $article['jenis_konten']);
            self::assertNotEmpty($article['isi']);
            self::assertStringStartsWith('https://', $article['gambar']);
            self::assertStringStartsWith('https://', $article['url_sumber']);
        }

        $this->getJson("/api/berita/{$edited->id}")
            ->assertOk()
            ->assertJsonPath('data.judul', 'Judul hasil penyuntingan')
            ->assertJsonPath('data.sumber', 'RRI Padang');
    }

    public function test_detail_returns_published_news_and_nullable_fields(): void
    {
        $item = $this->createBerita([
            'gambar' => null,
            'sumber' => null,
        ]);

        $this->getJson("/api/berita/{$item->id}")
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.id', $item->id)
            ->assertJsonPath('data.gambar', null)
            ->assertJsonPath('data.sumber', null);
    }

    public function test_local_image_paths_use_the_api_request_host_for_phone_clients(): void
    {
        $item = $this->createBerita([
            'gambar' => 'news/bnpb/bnpb-2026-05-agam-p20.jpeg',
        ]);
        $apiHost = 'http://192.168.18.49:8000';
        $imageUrl = $apiHost."/api/berita/{$item->id}/gambar";

        $this->getJson($apiHost.'/api/berita')
            ->assertOk()
            ->assertJsonPath('data.0.gambar', $imageUrl);

        $this->getJson($apiHost."/api/berita/{$item->id}")
            ->assertOk()
            ->assertJsonPath('data.gambar', $imageUrl);
    }

    public function test_local_image_endpoint_streams_public_image_with_web_cors(): void
    {
        $path = 'news/bnpb/bnpb-2026-05-agam-p20.jpeg';
        $photo = UploadedFile::fake()->image('berita.jpg');
        $contents = file_get_contents($photo->getRealPath());
        self::assertNotFalse($contents);

        Storage::fake('public');
        Storage::disk('public')->put($path, $contents);
        $item = $this->createBerita(['gambar' => $path]);

        $response = $this->withHeaders(['Origin' => 'http://localhost:5000'])
            ->get("/api/berita/{$item->id}/gambar")
            ->assertOk()
            ->assertHeader('Content-Type', 'image/jpeg')
            ->assertHeader('Access-Control-Allow-Origin', 'http://localhost:5000')
            ->assertHeader('X-Content-Type-Options', 'nosniff');

        self::assertSame($contents, $response->streamedContent());
    }

    public function test_detail_hides_missing_draft_and_future_news(): void
    {
        $draft = $this->createBerita(['status_publikasi' => 'draft']);
        $future = $this->createBerita([
            'waktu_publikasi' => '2026-10-24 09:00:00',
        ]);

        $this->getJson('/api/berita/999999')->assertNotFound();
        $this->getJson("/api/berita/{$draft->id}")->assertNotFound();
        $this->getJson("/api/berita/{$future->id}")->assertNotFound();
    }

    public function test_paginated_news_separates_archives_and_returns_summaries(): void
    {
        $boundary = $this->createBerita(['waktu_publikasi' => now()->subDays(30), 'sumber' => null]);
        $latest = $this->createBerita();
        $old = $this->createBerita(['waktu_publikasi' => now()->subDays(30)->subSecond()]);
        $bulletin = $this->createBerita([
            'sumber' => 'BNPB — Buletin Info Bencana',
            'isi' => "Banjir di Sumatera Barat.\n\nID kurasi internal: BNPB-1",
            'waktu_publikasi' => now(),
        ]);
        $warning = $this->createBerita(['jenis_konten' => 'peringatan', 'waktu_berakhir' => now()->addHour()]);
        $this->createBerita(['status_publikasi' => 'draft']);

        $this->getJson('/api/berita?edisi=terbaru&per_page=1')->assertOk()
            ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $latest->id)
            ->assertJsonPath('data.0.edisi', 'terbaru')->assertJsonPath('data.0.ringkasan', 'Isi berita uji.')
            ->assertJsonMissingPath('data.0.isi')->assertJsonPath('meta.has_more', true);
        $this->getJson('/api/berita?edisi=terbaru&per_page=1&page=2')->assertOk()
            ->assertJsonPath('data.0.id', $boundary->id)->assertJsonPath('meta.current_page', 2)
            ->assertJsonPath('meta.has_more', false);
        $this->getJson('/api/berita?edisi=arsip')->assertOk()
            ->assertJsonCount(2, 'data')->assertJsonPath('data.0.id', $bulletin->id)
            ->assertJsonPath('data.0.edisi', 'arsip')->assertJsonPath('data.1.id', $old->id);
        $this->getJson('/api/berita?edisi=semua')->assertOk()->assertJsonCount(4, 'data');
        $this->getJson('/api/berita')->assertOk()->assertJsonCount(5, 'data')
            ->assertJsonPath('data.0.isi', $bulletin->isi)->assertJsonFragment(['edisi' => 'peringatan', 'id' => $warning->id]);
        $this->getJson("/api/berita/{$bulletin->id}")->assertOk()
            ->assertJsonPath('data.isi', $bulletin->isi)->assertJsonPath('data.edisi', 'arsip')
            ->assertJsonPath('data.tanggal_kejadian', null);
        $this->getJson('/api/berita?edisi=lain&per_page=51&page=0')->assertUnprocessable()
            ->assertJsonValidationErrors(['edisi', 'per_page', 'page']);
    }

    public function test_paginated_news_applies_search_filters_and_pages_warnings(): void
    {
        $match = $this->createBerita([
            'judul' => 'Banjir di Agam',
            'kategori' => 'Banjir',
            'wilayah' => 'Kabupaten Agam',
            'waktu_kejadian' => '2026-10-10 08:00:00',
        ]);
        $other = $this->createBerita([
            'judul' => 'Banjir di Padang',
            'kategori' => 'Banjir',
            'wilayah' => 'Kota Padang',
            'waktu_kejadian' => '2026-10-11 08:00:00',
        ]);
        $bulletin = $this->createBerita([
            'judul' => 'Arsip banjir Agam',
            'kategori' => 'Banjir',
            'wilayah' => 'Kabupaten Agam',
            'sumber' => 'BNPB — Buletin Info Bencana',
            'waktu_publikasi' => '2026-09-01 08:00:00',
            'waktu_kejadian' => null,
            'tanggal_kejadian' => '2026-10-10',
            'isi' => "Banjir di Agam.\n\nTanggal kejadian menurut buletin: 2026-10-10.\n\nRujukan: Buletin Info Bencana BNPB.\n\nID kurasi internal: BNPB-9",
        ]);
        $warning = $this->createBerita([
            'judul' => 'Siaga banjir',
            'jenis_konten' => 'peringatan',
            'waktu_berakhir' => now()->addHour(),
        ]);
        $this->createBerita([
            'judul' => 'Peringatan kedaluwarsa',
            'jenis_konten' => 'peringatan',
            'waktu_berakhir' => now()->subMinute(),
        ]);

        $this->getJson('/api/berita?edisi=semua&q=agam&per_page=1')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $match->id)
            ->assertJsonPath('meta.has_more', true);
        $this->getJson('/api/berita?edisi=semua&q=agam&per_page=1&page=2')
            ->assertOk()
            ->assertJsonPath('data.0.id', $bulletin->id)
            ->assertJsonPath('meta.has_more', false);
        $this->getJson('/api/berita?edisi=semua&kategori=Banjir&wilayah=Agam&q=agam')
            ->assertOk()
            ->assertJsonCount(2, 'data');
        $this->assertSame('2026-10-10', $bulletin->fresh()->tanggal_kejadian?->toDateString());
        $this->getJson('/api/berita?edisi=semua&mulai=2026-10-10&selesai=2026-10-10')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonMissing(['id' => $other->id]);
        $this->getJson('/api/berita?edisi=semua&mulai=2026-09-01&selesai=2027-01-31')
            ->assertOk()
            ->assertJsonFragment(['id' => $bulletin->id]);
        $this->getJson('/api/berita?edisi=semua&wilayah=Padang')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $other->id);
        $this->getJson('/api/berita?edisi=semua&wilayah=Kota%20Padang')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $other->id);
        $this->getJson('/api/berita?edisi=peringatan')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $warning->id)
            ->assertJsonPath('data.0.edisi', 'peringatan')
            ->assertJsonPath('meta.edisi', 'peringatan');
        $this->getJson('/api/berita?edisi=semua&selesai=2026-10-10')
            ->assertOk()
            ->assertJsonCount(2, 'data');
        $this->getJson('/api/berita?mulai=2026-10-11&selesai=2026-10-10')
            ->assertOk()
            ->assertJsonCount(2, 'data');
        $this->getJson('/api/berita?edisi=semua&mulai=bukan-tanggal')->assertUnprocessable()
            ->assertJsonValidationErrors('mulai');
    }

    /** @param array<string, mixed> $overrides */
    private function createBerita(array $overrides = []): Berita
    {
        return Berita::query()->create(array_merge([
            'judul' => 'Berita uji',
            'kategori' => 'Erupsi',
            'isi' => 'Isi berita uji.',
            'gambar' => null,
            'sumber' => 'Sumber uji',
            'waktu_publikasi' => '2026-10-21 09:00:00',
            'status_publikasi' => 'published',
        ], $overrides));
    }
}
