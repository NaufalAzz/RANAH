<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class PengaduanApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_closed_complaints_do_not_store_data_or_attachments(): void
    {
        config(['mail.complaints_enabled' => false]);
        Storage::fake('local');
        Mail::fake();

        $this->post('/api/pengaduan', [
            ...$this->validPayload(),
            'media' => [UploadedFile::fake()->image('dokumentasi.jpg')],
        ], ['Accept' => 'application/json'])
            ->assertStatus(503)
            ->assertJsonPath('code', 'pengaduan_ditutup');

        $this->assertDatabaseCount('pengaduan', 0);
        $this->assertSame([], Storage::disk('local')->allFiles());
        Mail::assertNothingSent();
    }

    public function test_valid_complaint_is_saved_and_response_omits_reporter_details(): void
    {
        $this->travelTo(Carbon::parse('2026-10-24 10:15:00'));
        $payload = $this->validPayload();
        $payload['waktu_pengaduan'] = '2000-01-01 00:00:00';

        $response = $this->postJson('/api/pengaduan', $payload);

        $response
            ->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonStructure([
                'success',
                'message',
                'data' => ['id', 'waktu_pengaduan'],
            ])
            ->assertJsonMissing(['nama_pelapor' => 'Pelapor Uji'])
            ->assertJsonMissing(['nomor_telepon' => '081234567890']);

        $this->assertDatabaseHas('pengaduan', [
            'id' => $response->json('data.id'),
            'nama_pelapor' => 'Pelapor Uji',
            'nomor_telepon' => '081234567890',
            'kategori' => 'Masalah aplikasi',
            'lokasi_kejadian' => 'Lokasi Uji',
            'deskripsi' => 'Laporan uji, bukan kejadian resmi.',
            'media' => null,
            'waktu_pengaduan' => '2026-10-24 10:15:00',
        ]);
    }

    public function test_valid_photo_is_stored_privately_and_linked_to_complaint(): void
    {
        Storage::fake('local');
        $payload = $this->validPayload();
        $payload['media'] = [UploadedFile::fake()->image('dokumentasi.jpg')];

        $response = $this->post('/api/pengaduan', $payload, [
            'Accept' => 'application/json',
        ]);

        $response->assertCreated();
        $media = json_decode(
            (string) DB::table('pengaduan')
                ->where('id', $response->json('data.id'))
                ->value('media'),
            true,
        );

        $this->assertCount(1, $media);
        $this->assertSame('dokumentasi.jpg', $media[0]['nama']);
        Storage::disk('local')->assertExists($media[0]['path']);
        $this->assertStringStartsWith('pengaduan/', $media[0]['path']);
    }

    public function test_non_image_or_excessive_photo_attachments_are_rejected(): void
    {
        Storage::fake('local');
        $payload = $this->validPayload();
        $payload['media'] = [UploadedFile::fake()->create('catatan.pdf', 50, 'application/pdf')];

        $this->post('/api/pengaduan', $payload, [
            'Accept' => 'application/json',
        ])->assertUnprocessable()->assertJsonValidationErrors('media.0');

        $payload['media'] = [
            UploadedFile::fake()->image('satu.jpg'),
            UploadedFile::fake()->image('dua.jpg'),
            UploadedFile::fake()->image('tiga.jpg'),
            UploadedFile::fake()->image('empat.jpg'),
        ];
        $this->post('/api/pengaduan', $payload, [
            'Accept' => 'application/json',
        ])->assertUnprocessable()->assertJsonValidationErrors('media');

        $this->assertDatabaseCount('pengaduan', 0);
        $this->assertSame([], Storage::disk('local')->allFiles('pengaduan'));
    }

    public function test_required_fields_and_consent_are_validated_without_saving(): void
    {
        $response = $this->postJson('/api/pengaduan', []);

        $response
            ->assertUnprocessable()
            ->assertJsonValidationErrors([
                'nama_pelapor',
                'email_pelapor',
                'kategori',
                'lokasi_kejadian',
                'deskripsi',
                'persetujuan',
            ]);

        $this->assertDatabaseCount('pengaduan', 0);
    }

    public function test_invalid_category_and_coordinates_are_rejected(): void
    {
        $payload = $this->validPayload();
        $payload['kategori'] = 'Status resmi palsu';
        $payload['latitude'] = 91;
        $payload['longitude'] = -181;
        $payload['persetujuan'] = false;

        $response = $this->postJson('/api/pengaduan', $payload);

        $response
            ->assertUnprocessable()
            ->assertJsonValidationErrors([
                'kategori',
                'latitude',
                'longitude',
                'persetujuan',
            ]);

        $this->assertDatabaseCount('pengaduan', 0);
    }

    public function test_public_read_route_is_not_available(): void
    {
        $this->getJson('/api/pengaduan')->assertMethodNotAllowed();
    }

    public function test_submission_rate_limit_rejects_sixth_request_in_a_minute(): void
    {
        for ($attempt = 0; $attempt < 5; $attempt++) {
            $this->postJson('/api/pengaduan', $this->validPayload())
                ->assertCreated();
        }

        $this->postJson('/api/pengaduan', $this->validPayload())
            ->assertTooManyRequests();

        $this->assertDatabaseCount('pengaduan', 5);
    }

    public function test_new_complaint_is_emailed_once_to_configured_team_when_mail_is_sent(): void
    {
        config(['mail.complaint_to' => 'tim@ranah.test', 'mail.default' => 'array']);
        $payload = $this->validPayload();
        unset($payload['nomor_telepon']);
        $payload['email_pelapor'] = 'pelapor@example.com';
        $this->postJson('/api/pengaduan', $payload)
            ->assertCreated()
            ->assertJsonMissing(['email_pelapor' => 'pelapor@example.com']);
        $this->assertDatabaseHas('pengaduan', [
            'email_pelapor' => 'pelapor@example.com',
            'nomor_telepon' => null,
        ]);

        $sent = app('mailer')->getSymfonyTransport()->messages();
        $this->assertCount(1, $sent);
        $email = $sent->first()->getOriginalMessage();
        $this->assertSame(['tim@ranah.test'], array_map(fn ($to) => $to->getAddress(), $email->getTo()));
        $this->assertSame(['pelapor@example.com'], array_map(fn ($to) => $to->getAddress(), $email->getReplyTo()));
        $this->assertNotSame('pelapor@example.com', $email->getFrom()[0]->getAddress());
        $this->assertStringContainsString('Pengaduan RANAH #', $email->getSubject());
        $this->assertStringContainsString('Pelapor Uji', $email->getTextBody());
        $this->assertStringContainsString('Lampiran privat: 0 foto', $email->getTextBody());
    }

    public function test_invalid_email_is_rejected_without_saving_even_with_a_legacy_phone(): void
    {
        $payload = $this->validPayload();
        $payload['email_pelapor'] = "pelapor@example.com\r\nBcc: lain@example.com";
        $this->postJson('/api/pengaduan', $payload)
            ->assertUnprocessable()
            ->assertJsonValidationErrors('email_pelapor');
        $this->assertDatabaseCount('pengaduan', 0);
    }

    public function test_repeated_email_is_limited_per_ip_without_adding_reports_or_mail(): void
    {
        config(['mail.complaint_to' => 'tim@ranah.test', 'mail.default' => 'array']);
        $payload = $this->validPayload();
        $payload['email_pelapor'] = 'pelapor@example.com';
        for ($attempt = 0; $attempt < 3; $attempt++) {
            $this->postJson('/api/pengaduan', $payload)->assertCreated();
        }
        $payload['email_pelapor'] = 'PELAPOR@EXAMPLE.COM';
        $this->postJson('/api/pengaduan', $payload)
            ->assertTooManyRequests()
            ->assertHeader('Retry-After');
        $this->assertDatabaseCount('pengaduan', 3);
        $this->assertCount(3, app('mailer')->getSymfonyTransport()->messages());

        $this->withServerVariables(['REMOTE_ADDR' => '192.0.2.25'])
            ->postJson('/api/pengaduan', $payload)->assertCreated();
    }

    public function test_ip_hourly_limit_applies_after_minute_window_resets(): void
    {
        for ($minute = 0; $minute < 4; $minute++) {
            for ($attempt = 0; $attempt < 5; $attempt++) {
                $this->postJson('/api/pengaduan', $this->validPayload())->assertCreated();
            }
            $this->travel(61)->seconds();
        }
        $this->postJson('/api/pengaduan', $this->validPayload())->assertTooManyRequests();
        $this->assertDatabaseCount('pengaduan', 20);
    }

    public function test_complaint_email_is_not_sent_without_recipient_or_on_replay(): void
    {
        config(['mail.complaint_to' => null, 'mail.default' => 'array']);
        $payload = $this->validPayload();
        $payload['submission_key'] = str_repeat('a', 32);

        $this->postJson('/api/pengaduan', $payload)->assertCreated();
        $transport = app('mailer')->getSymfonyTransport();
        $this->assertCount(0, $transport->messages());

        config(['mail.complaint_to' => 'tim@ranah.test']);
        $payload['submission_key'] = str_repeat('b', 32);
        $this->postJson('/api/pengaduan', $payload)->assertCreated();
        $this->assertCount(1, $transport->messages());

        $this->postJson('/api/pengaduan', $payload)->assertCreated();
        $this->assertCount(1, $transport->messages());
    }

    public function test_mail_failure_does_not_fail_stored_complaint(): void
    {
        config(['mail.complaint_to' => 'tim@ranah.test']);
        Mail::shouldReceive('raw')->once()->andThrow(new \RuntimeException('SMTP down'));

        $this->postJson('/api/pengaduan', $this->validPayload())->assertCreated();

        $this->assertDatabaseCount('pengaduan', 1);
    }

    /** @return array<string, mixed> */
    private function validPayload(): array
    {
        return [
            'nama_pelapor' => 'Pelapor Uji',
            'nomor_telepon' => '081234567890',
            'kategori' => 'Masalah aplikasi',
            'lokasi_kejadian' => 'Lokasi Uji',
            'deskripsi' => 'Laporan uji, bukan kejadian resmi.',
            'persetujuan' => true,
        ];
    }
}
