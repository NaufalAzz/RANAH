<?php

namespace App\Http\Controllers;

use App\Services\BmkgForecastService;
use App\Services\BmkgSyncStatus;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class BmkgForecastController extends Controller
{
    public function areas(BmkgForecastService $forecasts, BmkgSyncStatus $statuses): JsonResponse
    {
        return response()->json([
            'success' => true,
            'message' => $forecasts->configuredAreas() === []
                ? 'Belum ada kode ADM4 Sumatera Barat yang tervalidasi dan dikonfigurasi.'
                : 'Daftar wilayah prakiraan BMKG yang dikonfigurasi.',
            'data' => array_map(static fn (array $area): array => [
                'adm4' => $area['adm4'],
                'desa' => $area['desa'],
                'kecamatan' => $area['kecamatan'],
                'kotkab' => $area['kotkab'],
                'provinsi' => $area['provinsi'],
            ], $forecasts->configuredAreas()),
            'meta' => ['status_sinkronisasi' => $statuses->get('forecasts')],
        ]);
    }

    public function show(
        Request $request,
        string $adm4,
        BmkgForecastService $forecasts,
        BmkgSyncStatus $statuses,
    ): JsonResponse {
        $area = collect($forecasts->configuredAreas())->firstWhere('adm4', $adm4);
        if ($area === null) {
            return response()->json([
                'success' => false,
                'message' => 'Kode wilayah ini belum tersedia dalam daftar ADM4 Sumatera Barat yang diverifikasi.',
                'error_code' => 'wilayah_belum_terkonfigurasi',
            ], 404);
        }

        $forecast = $forecasts->currentForecast($adm4);
        if ($forecast === null) {
            return response()->json([
                'success' => true,
                'message' => 'Prakiraan belum tersedia; sinkronisasi terjadwal belum berhasil untuk wilayah ini.',
                'data' => null,
                'meta' => [
                    'status' => 'belum_tersedia',
                    'status_sinkronisasi' => $statuses->get('forecasts'),
                ],
            ]);
        }

        $status = $forecast['status'];

        return response()->json([
            'success' => true,
            'message' => $status === 'tersedia'
                ? 'Prakiraan BMKG tersedia untuk wilayah terpilih.'
                : ($status === 'data_lama'
                    ? 'Data terakhir masih ditampilkan dengan penanda waktu lama.'
                    : 'Tidak ada interval prakiraan mendatang pada data tersimpan.'),
            'data' => $forecast['data'],
            'meta' => [
                'status' => $status,
                'data_stale' => $forecast['stale'],
                'status_sinkronisasi' => $statuses->get('forecasts'),
            ],
        ]);
    }
}
