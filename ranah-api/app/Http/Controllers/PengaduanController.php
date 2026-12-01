<?php

namespace App\Http\Controllers;

use App\Models\Pengaduan;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Throwable;

class PengaduanController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'nama_pelapor' => ['required', 'string', 'max:150'],
            'nomor_telepon' => [
                'bail',
                'required',
                'string',
                'max:30',
                'regex:/^\+?[0-9][0-9\s().-]*$/',
                function (string $attribute, mixed $value, \Closure $fail): void {
                    if (strlen(preg_replace('/\D/', '', (string) $value)) < 8) {
                        $fail('Masukkan nomor telepon yang valid.');
                    }
                },
            ],
            'kategori' => [
                'required',
                'string',
                Rule::in([
                    'Erupsi gunung api',
                    'Gempa bumi',
                    'Banjir',
                    'Tsunami',
                    'Lainnya',
                ]),
            ],
            'lokasi_kejadian' => ['required', 'string', 'max:255'],
            'latitude' => ['nullable', 'required_with:longitude', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'required_with:latitude', 'numeric', 'between:-180,180'],
            'deskripsi' => ['required', 'string', 'min:10', 'max:10000'],
            'persetujuan' => ['required', 'accepted'],
            'media' => ['nullable', 'array', 'max:3'],
            'media.*' => ['required', 'file', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
            'submission_key' => ['nullable', 'string', 'regex:/^[a-f0-9]{32}$/'],
        ], [
            'required' => ':attribute wajib diisi.',
            'required_with' => ':attribute wajib diisi bersama koordinat pasangannya.',
            'string' => ':attribute harus berupa teks.',
            'max.string' => ':attribute maksimal :max karakter.',
            'min.string' => ':attribute minimal :min karakter.',
            'max.array' => 'Pilih maksimal tiga foto.',
            'max.file' => 'Ukuran foto maksimal 5 MB.',
            'accepted' => 'Persetujuan diperlukan sebelum mengirim.',
            'in' => 'Pilih kategori pengaduan yang tersedia.',
            'regex' => 'Format :attribute tidak valid.',
            'numeric' => ':attribute harus berupa angka.',
            'between' => ':attribute harus berada antara :min dan :max.',
            'image' => 'Lampiran harus berupa foto JPG, PNG, atau WebP.',
            'mimes' => 'Lampiran harus berupa foto JPG, PNG, atau WebP.',
            'file' => 'Lampiran tidak dapat dibaca sebagai file.',
            'array' => 'Lampiran harus berupa daftar foto.',
        ], [
            'nama_pelapor' => 'Nama pelapor',
            'nomor_telepon' => 'Nomor telepon',
            'lokasi_kejadian' => 'Lokasi kejadian',
            'deskripsi' => 'Deskripsi kejadian',
            'kategori' => 'Kategori',
            'latitude' => 'Lintang',
            'longitude' => 'Bujur',
            'persetujuan' => 'Persetujuan',
            'media' => 'Lampiran',
        ]);

        $key = $validated['submission_key'] ?? null;
        $fingerprint = $validated;
        $fingerprint['persetujuan'] = true;
        unset($fingerprint['submission_key'], $fingerprint['media']);
        $fingerprint['media'] = array_map(
            fn ($file): string => hash_file('sha256', $file->getRealPath()),
            $request->file('media', []),
        );
        $hash = hash('sha256', json_encode($fingerprint, JSON_THROW_ON_ERROR));
        if ($key !== null && ($existing = Pengaduan::query()->where('submission_key', $key)->first())) {
            return $this->replay($existing, $hash);
        }

        $storedMedia = [];
        try {
            foreach ($request->file('media', []) as $file) {
                $path = $file->store('pengaduan', 'local');
                if (! is_string($path)) {
                    throw new \RuntimeException('Lampiran gagal disimpan.');
                }

                $storedMedia[] = [
                    'path' => $path,
                    'nama' => $file->getClientOriginalName(),
                    'mime' => $file->getMimeType(),
                    'ukuran' => $file->getSize(),
                ];
            }

            $pengaduan = DB::transaction(fn () => Pengaduan::query()->create([
                'nama_pelapor' => $validated['nama_pelapor'],
                'nomor_telepon' => $validated['nomor_telepon'],
                'kategori' => $validated['kategori'],
                'lokasi_kejadian' => $validated['lokasi_kejadian'],
                'latitude' => $validated['latitude'] ?? null,
                'longitude' => $validated['longitude'] ?? null,
                'deskripsi' => $validated['deskripsi'],
                'media' => $storedMedia ?: null,
                'waktu_pengaduan' => now(),
                'submission_key' => $key,
                'submission_hash' => $key === null ? null : $hash,
            ]));
        } catch (UniqueConstraintViolationException $exception) {
            Storage::disk('local')->delete(array_column($storedMedia, 'path'));
            $existing = $key === null ? null : Pengaduan::query()->where('submission_key', $key)->first();
            if ($existing !== null) {
                return $this->replay($existing, $hash);
            }
            throw $exception;
        } catch (Throwable $exception) {
            Storage::disk('local')->delete(array_column($storedMedia, 'path'));
            throw $exception;
        }

        return $this->receipt($pengaduan);
    }

    private function replay(Pengaduan $pengaduan, string $hash): JsonResponse
    {
        if (! hash_equals($pengaduan->submission_hash, $hash)) {
            return response()->json([
                'success' => false,
                'message' => 'Kunci pengiriman sudah dipakai untuk data berbeda. Periksa kembali pengaduan.',
            ], 409);
        }

        return $this->receipt($pengaduan);
    }

    private function receipt(Pengaduan $pengaduan): JsonResponse
    {
        return response()->json([
            'success' => true,
            'message' => 'Pengaduan berhasil diterima.',
            'data' => [
                'id' => $pengaduan->id,
                'waktu_pengaduan' => $pengaduan->waktu_pengaduan,
            ],
        ], 201);
    }
}
