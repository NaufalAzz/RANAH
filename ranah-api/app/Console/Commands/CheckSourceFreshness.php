<?php

namespace App\Console\Commands;

use App\Models\Gunung;
use App\Services\BmkgForecastService;
use App\Services\BmkgSyncStatus;
use Carbon\CarbonImmutable;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('ranah:status-sumber')]
#[Description('Periksa kesegaran sumber BMKG dan daftar MAGMA dari data yang sudah tersimpan.')]
class CheckSourceFreshness extends Command
{
    public function handle(BmkgSyncStatus $statuses, BmkgForecastService $forecasts): int
    {
        $now = CarbonImmutable::now();
        $healthy = true;
        $rows = [];

        foreach (['earthquakes' => 20, 'weather_alerts' => 20, 'forecasts' => 18 * 60] as $feed => $maxMinutes) {
            $sync = $statuses->get($feed);
            $lastSuccess = $sync['last_success_at'];
            $status = $sync['status'];
            if ($status === 'berhasil' && ($lastSuccess === null || CarbonImmutable::parse($lastSuccess)->lessThan($now->subMinutes($maxMinutes)))) {
                $status = 'data_lama';
            }
            $rows[] = ['BMKG '.$feed, $status, $lastSuccess ?? '—'];
            $healthy = $healthy && $status === 'berhasil';
        }

        $areas = $forecasts->configuredAreas();
        if ($areas === []) {
            $rows[] = ['Prakiraan ADM4', 'wilayah_belum_terkonfigurasi', '—'];
            $healthy = false;
        }
        foreach ($areas as $area) {
            $forecast = $forecasts->currentForecast($area['adm4']);
            $status = $forecast['status'] ?? 'belum_tersedia';
            $rows[] = ['Prakiraan '.$area['adm4'], $status, $forecast['data']['waktu_data_dibuat'] ?? '—'];
            $healthy = $healthy && $status === 'tersedia';
        }

        $latestListing = Gunung::query()->where('sumber_data', 'MAGMA Indonesia')->max('waktu_pengambilan');
        $magmaFresh = $latestListing !== null && CarbonImmutable::parse($latestListing)->greaterThanOrEqualTo($now->subHours(10));
        $rows[] = ['MAGMA (daftar terakhir tersimpan)', $magmaFresh ? 'tersedia' : 'lama_atau_belum_tersedia', $latestListing ?? '—'];

        $this->table(['Sumber', 'Status', 'Waktu sumber/keberhasilan'], $rows);

        return $healthy && $magmaFresh ? self::SUCCESS : self::FAILURE;
    }
}
