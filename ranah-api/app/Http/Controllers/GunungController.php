<?php

namespace App\Http\Controllers;

use App\Models\Gunung;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class GunungController extends Controller
{
    public function index(): JsonResponse
    {
        $gunung = Gunung::query()
            ->where('aktif', true)
            ->orderBy('nama')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Daftar gunung berhasil diambil.',
            'data' => $gunung,
        ]);
    }

    public function show(Request $request, int $id): JsonResponse
    {
        $gunung = Gunung::query()
            ->where('aktif', true)
            ->find($id);

        if ($gunung === null) {
            return response()->json([
                'success' => false,
                'message' => 'Data gunung tidak ditemukan atau tidak aktif.',
                'data' => null,
            ], 404);
        }

        $reports = $gunung->laporan()->orderByDesc('waktu_publikasi')->orderByDesc('id');
        $compact = $request->query('laporan') === 'ringkas';

        if ($compact) {
            $latest = (clone $reports)->first();
            $selected = $latest === null ? [] : [$latest];
            if ($latest !== null && strtolower(trim((string) $latest->sumber)) !== 'magma indonesia') {
                $official = $reports->whereRaw('LOWER(TRIM(sumber)) = ?', ['magma indonesia'])->first();
                if ($official !== null && ! $official->is($latest)) {
                    $selected[] = $official;
                }
            }
        } else {
            $selected = $reports->get();
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail gunung berhasil diambil.',
            'data' => [
                'gunung' => $gunung,
                'laporan' => $selected,
                ...($compact ? ['laporan_lengkap' => false] : []),
            ],
        ]);
    }
}
