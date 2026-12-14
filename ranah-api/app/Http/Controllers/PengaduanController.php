<?php

namespace App\Http\Controllers;

use App\Models\Pengaduan;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Mail\Message;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Throwable;

class PengaduanController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        if (! config('mail.complaints_enabled')) {
            return response()->json([
                'success' => false,
                'code' => 'pengaduan_ditutup',
                'message' => 'Pengaduan aplikasi belum dibuka.',
            ], 503);
        }

        $validated = $request->validate([
            'nama_pelapor' => ['required', 'string', 'max:150'],
            'email_pelapor' => ['nullable', 'required_without:nomor_telepon', 'string', 'max:254', 'not_regex:/[\x00-\x1f\x7f]/', 'email:rfc'],
            'nomor_telepon' => [
                'bail',
                'nullable',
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
                    'Masalah aplikasi',
                    'Data tidak akurat',
                    'Saran fitur',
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
            'email_pelapor.required_without' => 'Email pelapor wajib diisi.',
            'email_pelapor.email' => 'Masukkan alamat email yang valid.',
            'email_pelapor.not_regex' => 'Masukkan alamat email yang valid.',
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
            'email_pelapor' => 'Email pelapor',
            'nomor_telepon' => 'Nomor telepon',
            'lokasi_kejadian' => 'Halaman atau fitur',
            'deskripsi' => 'Deskripsi masalah',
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
        if (($fingerprint['email_pelapor'] ?? null) === null) {
            unset($fingerprint['email_pelapor']);
        }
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
                'email_pelapor' => $validated['email_pelapor'] ?? null,
                'nomor_telepon' => $validated['nomor_telepon'] ?? null,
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

        $this->notifyComplaint($pengaduan);

        return $this->receipt($pengaduan);
    }

    private function notifyComplaint(Pengaduan $pengaduan): void
    {
        $recipient = trim((string) config('mail.complaint_to', ''));
        if ($recipient === '') {
            return;
        }

        try {
            Mail::raw(
                $this->complaintText($pengaduan),
                function (Message $message) use ($pengaduan, $recipient): void {
                    $message->to($recipient)
                        ->subject("Pengaduan RANAH #{$pengaduan->id} - {$pengaduan->kategori}");
                    if ($pengaduan->email_pelapor !== null) {
                        $message->replyTo($pengaduan->email_pelapor);
                    }
                },
            );
        } catch (Throwable $exception) {
            Log::error('Email pengaduan gagal dikirim.', [
                'pengaduan_id' => $pengaduan->id,
                'exception' => $exception::class,
            ]);
        }
    }

    private function complaintText(Pengaduan $pengaduan): string
    {
        $media = $pengaduan->media ?? [];
        $lines = [
            "Pengaduan RANAH #{$pengaduan->id}",
            'Diterima: '.$pengaduan->waktu_pengaduan?->toIso8601String(),
            "Kategori: {$pengaduan->kategori}",
            "Halaman, fitur, atau lokasi: {$pengaduan->lokasi_kejadian}",
        ];

        if ($pengaduan->latitude !== null && $pengaduan->longitude !== null) {
            $lines[] = "Koordinat: {$pengaduan->latitude}, {$pengaduan->longitude}";
        }

        $lines[] = '';
        $lines[] = 'Deskripsi:';
        $lines[] = $pengaduan->deskripsi;
        $lines[] = '';
        $lines[] = "Pelapor: {$pengaduan->nama_pelapor}";
        if ($pengaduan->email_pelapor !== null) {
            $lines[] = "Email pelapor (belum diverifikasi): {$pengaduan->email_pelapor}";
        }
        if ($pengaduan->nomor_telepon !== null) {
            $lines[] = "Telepon: {$pengaduan->nomor_telepon}";
        }
        $lines[] = '';
        $lines[] = 'Lampiran privat: '.count($media).' foto (tidak dilampirkan di email).';
        foreach ($media as $item) {
            $lines[] = '- '.($item['nama'] ?? 'tanpa nama');
        }

        return implode(PHP_EOL, $lines);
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
