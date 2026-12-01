<?php

namespace Tests\Feature;

use App\Models\Pengaduan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class PengaduanValidationTest extends TestCase
{
    use RefreshDatabase;

    #[DataProvider('invalidInputs')]
    public function test_invalid_input_returns_422_without_persisting(string $field, mixed $value): void
    {
        $payload = $this->payload();
        $payload[$field] = $value;

        $this->postJson('/api/pengaduan', $payload)
            ->assertUnprocessable()->assertJsonValidationErrors(match ($field) {
                'latitude' => 'longitude', 'longitude' => 'latitude', default => $field,
            });
        $this->assertDatabaseCount('pengaduan', 0);
    }

    public static function invalidInputs(): array
    {
        return [
            'name too long' => ['nama_pelapor', str_repeat('a', 151)],
            'name whitespace' => ['nama_pelapor', '   '],
            'name wrong type' => ['nama_pelapor', ['nama']],
            'phone without digits' => ['nomor_telepon', '+().-'],
            'phone too short' => ['nomor_telepon', '1234567'],
            'phone wrong type' => ['nomor_telepon', ['08123456789']],
            'phone letters' => ['nomor_telepon', 'abc08123456789'],
            'phone misplaced plus' => ['nomor_telepon', '0812+3456789'],
            'phone too long' => ['nomor_telepon', str_repeat('1', 31)],
            'location too long' => ['lokasi_kejadian', str_repeat('a', 256)],
            'description too short' => ['deskripsi', '123456789'],
            'description too long' => ['deskripsi', str_repeat('a', 10001)],
            'latitude unpaired' => ['latitude', -0.9],
            'longitude unpaired' => ['longitude', 100.3],
            'unknown category' => ['kategori', 'Kategori asing'],
            'consent refused' => ['persetujuan', false],
            'invalid retry key' => ['submission_key', '../unsafe'],
        ];
    }

    public function test_boundary_values_and_paired_coordinates_are_saved(): void
    {
        $payload = array_replace($this->payload(), [
            'nama_pelapor' => str_repeat('a', 150),
            'nomor_telepon' => '12345678',
            'lokasi_kejadian' => str_repeat('a', 255),
            'deskripsi' => str_repeat('a', 10000),
            'latitude' => -90,
            'longitude' => 180,
        ]);

        $this->postJson('/api/pengaduan', $payload)->assertCreated();
        $this->assertDatabaseHas('pengaduan', ['latitude' => -90, 'longitude' => 180, 'deskripsi' => str_repeat('a', 10000)]);
    }

    public function test_validation_messages_are_specific_and_indonesian(): void
    {
        $this->postJson('/api/pengaduan', [])
            ->assertUnprocessable()
            ->assertJsonPath('errors.nama_pelapor.0', 'Nama pelapor wajib diisi.')
            ->assertJsonPath('errors.deskripsi.0', 'Deskripsi kejadian wajib diisi.');
    }

    public function test_retry_returns_the_same_receipt_without_duplicating_private_photos(): void
    {
        Storage::fake('local');
        $payload = $this->payload() + ['submission_key' => str_repeat('a', 32),
            'media' => [UploadedFile::fake()->image('foto.jpg')]];
        $first = $this->post('/api/pengaduan', $payload, ['Accept' => 'application/json'])->assertCreated();

        $this->post('/api/pengaduan', $payload, ['Accept' => 'application/json'])
            ->assertCreated()->assertJsonPath('data.id', $first->json('data.id'));
        $this->assertDatabaseCount('pengaduan', 1);
        $this->assertCount(1, Storage::disk('local')->allFiles('pengaduan'));
    }

    public function test_same_key_with_changed_data_returns_409(): void
    {
        $payload = $this->payload() + ['submission_key' => str_repeat('b', 32)];
        $this->postJson('/api/pengaduan', $payload)->assertCreated();
        $payload['deskripsi'] = 'Data berbeda untuk percobaan kedua.';

        $this->postJson('/api/pengaduan', $payload)->assertConflict()->assertJsonPath('success', false);
        $this->assertDatabaseCount('pengaduan', 1);
        $this->assertDatabaseHas('pengaduan', ['deskripsi' => $this->payload()['deskripsi']]);
    }

    public function test_database_failure_removes_uploaded_photo_and_allows_retry(): void
    {
        Storage::fake('local');
        Pengaduan::creating(function (): void {
            throw new \RuntimeException('Simulated storage failure');
        });
        $payload = $this->payload() + ['media' => [UploadedFile::fake()->image('foto.jpg')]];
        try {
            $this->post('/api/pengaduan', $payload, ['Accept' => 'application/json'])
                ->assertServerError()
                ->assertJsonPath('message', 'Layanan sementara bermasalah. Silakan coba lagi beberapa saat.')
                ->assertJsonMissingPath('exception');
            $this->assertDatabaseCount('pengaduan', 0);
            $this->assertSame([], Storage::disk('local')->allFiles('pengaduan'));
        } finally {
            Pengaduan::flushEventListeners();
        }
        $this->post('/api/pengaduan', $payload, ['Accept' => 'application/json'])->assertCreated();
        $this->assertDatabaseCount('pengaduan', 1);
    }

    public function test_oversized_photo_is_rejected_without_writes(): void
    {
        Storage::fake('local');
        $payload = $this->payload() + ['media' => [UploadedFile::fake()->image('foto.jpg')->size(5121)]];

        $this->post('/api/pengaduan', $payload, ['Accept' => 'application/json'])
            ->assertUnprocessable()->assertJsonValidationErrors('media.0');
        $this->assertDatabaseCount('pengaduan', 0);
        $this->assertSame([], Storage::disk('local')->allFiles());
    }

    public function test_server_owned_fields_cannot_be_injected_and_identity_is_private(): void
    {
        $this->postJson('/api/pengaduan', $this->payload() + [
            'id' => 9999, 'status' => 'selesai', 'waktu_pengaduan' => '2000-01-01',
        ])->assertCreated()->assertJsonMissing(['id' => 9999]);

        $model = Pengaduan::query()->firstOrFail();
        $this->assertNotSame(9999, $model->id);
        $this->assertArrayNotHasKey('nomor_telepon', $model->toArray());
        $this->assertArrayNotHasKey('submission_key', $model->toArray());
        $this->getJson('/api/user')->assertUnauthorized();
        $this->getJson('/api/pengaduan')->assertMethodNotAllowed();
        $this->deleteJson('/api/pengaduan/'.$model->id)->assertNotFound();
    }

    private function payload(): array
    {
        return [
            'nama_pelapor' => 'Pelapor QA', 'nomor_telepon' => '081234567890',
            'kategori' => 'Banjir', 'lokasi_kejadian' => 'Lokasi pengujian',
            'deskripsi' => 'Laporan QA untuk pengujian saja.', 'persetujuan' => true,
        ];
    }
}
