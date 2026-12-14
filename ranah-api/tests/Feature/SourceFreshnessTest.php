<?php

namespace Tests\Feature;

use App\Models\Gunung;
use App\Services\BmkgSyncStatus;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class SourceFreshnessTest extends TestCase
{
    use RefreshDatabase;

    public function test_source_status_distinguishes_healthy_empty_feed_from_stale_or_partial_data(): void
    {
        $this->freezeTime();
        Http::fake();
        config(['bmkg.weather_areas' => []]);
        $this->artisan('ranah:status-sumber')->assertFailed();

        config(['bmkg.weather_areas' => [[
            'adm4' => '13.71.09.1001',
            'desa' => 'Kelurahan Uji',
            'kecamatan' => 'Kecamatan Uji',
            'kotkab' => 'Kota Padang',
            'provinsi' => 'Sumatera Barat',
            'sumber_kode' => '300.2.2-2138',
            'terverifikasi' => true,
        ]]]);
        $statuses = app(BmkgSyncStatus::class);
        $statuses->succeeded('earthquakes', 0);
        $statuses->succeeded('weather_alerts', 0);
        $statuses->succeeded('forecasts', 1);
        Gunung::query()->create([
            'nama' => 'Gunung Uji',
            'provinsi' => 'Sumatera Barat',
            'sumber_data' => 'MAGMA Indonesia',
            'waktu_pengambilan' => now(),
        ]);

        $this->artisan('ranah:status-sumber')->assertFailed();

        Cache::put('bmkg_forecast_13_71_09_1001', [
            'waktu_data_dibuat' => now()->toIso8601String(),
            'prakiraan' => [['waktu_utc' => now()->addMinutes(25)->toIso8601String()]],
        ]);
        $this->artisan('ranah:status-sumber')->assertSuccessful();

        $statuses->partial('forecasts', 1, 1);
        $this->artisan('ranah:status-sumber')->assertFailed();

        $statuses->succeeded('forecasts', 1);
        $this->travel(30)->minutes();
        $this->artisan('ranah:status-sumber')->assertFailed();
        $statuses->succeeded('earthquakes', 0);
        $statuses->succeeded('weather_alerts', 0);
        $this->artisan('ranah:status-sumber')->assertFailed();
        Http::assertNothingSent();
    }
}
