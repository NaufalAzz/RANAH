<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class EvacuationAdviceTest extends TestCase
{
    private const PATH = '/api/evakuasi/rekomendasi-ai';

    private function payload(): array
    {
        return [
            'latitude' => -0.401561, 'longitude' => 100.407422, 'volcano_name' => 'Marapi',
            'alert_level' => 4, 'alert_label' => 'Awas', 'in_krb' => true, 'krb_zone' => 'KRB II', 'is_simulation' => true,
            'candidate_routes' => [
                ['id' => 'a', 'destination_name' => 'Bukittinggi', 'distance_km' => 12.7, 'duration_minutes' => 11, 'exits_krb' => true],
                ['id' => 'b', 'destination_name' => 'Agam', 'distance_km' => 8, 'duration_minutes' => 15, 'exits_krb' => true],
            ],
        ];
    }

    public function test_only_valid_choices_are_cached_and_coordinates_never_reach_provider(): void
    {
        config(['services.ai_evacuation.api_key' => null]);
        $payload = $this->payload();
        $template = $this->postJson(self::PATH, $payload)->assertOk()->assertJsonPath('source', 'fallback')
            ->assertJsonPath('data.selected_route_id', 'b')->json('data');
        config(['services.ai_evacuation.enabled' => true, 'services.ai_evacuation.api_key' => 'fake',
            'services.ai_evacuation.model' => 'fixture', 'services.ai_evacuation.endpoint' => 'https://provider.test/v1/']);
        $answer = fn (string $id): array => ['choices' => [['message' => ['content' => "Result <THINK>draft\n{}</THINK>\n```json\n".json_encode(array_replace($template, [
            'selected_route_id' => $id, 'alasan_rute' => 'waktu',
        ]))."\n```"]]]];
        Http::fake(['provider.test/*' => Http::sequence()->push($answer('unknown'))->push($answer('r0'))]);
        $this->postJson(self::PATH, $payload)->assertOk()->assertJsonPath('fallback_reason', 'invalid_schema');
        $this->postJson(self::PATH, $payload)->assertOk()->assertJsonPath('source', 'ai')->assertJsonPath('data.selected_route_id', 'a');
        $payload['candidate_routes'] = array_reverse($payload['candidate_routes']);
        $this->postJson(self::PATH, $payload)->assertJsonPath('cached', true)->assertJsonPath('data.selected_route_id', 'a');
        Http::assertSentCount(2);
        Http::assertSent(fn ($request): bool => $request->url() === 'https://provider.test/v1/chat/completions'
            && ! str_contains($request->body(), '100.407422') && ! str_contains($request->body(), 'Bukittinggi'));
    }

    public function test_normal_level_uses_no_routes_and_provider_errors_are_not_cached(): void
    {
        config(['services.ai_evacuation.enabled' => true, 'services.ai_evacuation.api_key' => 'private-test-token',
            'services.ai_evacuation.model' => 'fixture', 'services.ai_evacuation.endpoint' => 'https://provider.test/custom/chat/completions/']);
        Http::fake(['provider.test/*' => Http::sequence()->push('private-test-token', 401)->push(['choices' => [['finish_reason' => 'length']]])]);
        $payload = array_replace($this->payload(), ['alert_level' => 1, 'alert_label' => 'Normal']);
        foreach (['upstream_http_401', 'token_limit'] as $reason) {
            $this->postJson(self::PATH, $payload)->assertOk()->assertJsonPath('fallback_reason', $reason)
                ->assertJsonPath('data.selected_route_id', null)->assertDontSee('private-test-token');
        }
        Http::assertSentCount(2);
        Http::assertSent(fn ($request): bool => $request->url() === 'https://provider.test/custom/chat/completions'
            && ! isset($request['response_format']) && ! str_contains($request->body(), 'Bukittinggi'));
    }

    public function test_outside_has_no_route_and_rejects_extra_prompt_or_geometry(): void
    {
        Http::fake();
        config(['services.ai_evacuation.enabled' => false]);
        $payload = $this->payload();
        $this->postJson(self::PATH, $payload + ['prompt' => 'other'])->assertUnprocessable();
        $payload['candidate_routes'][0]['geometry'] = [[1, 2]];
        $this->postJson(self::PATH, $payload)->assertUnprocessable();
        $payload['in_krb'] = false;
        unset($payload['krb_zone'], $payload['candidate_routes']);
        $this->postJson(self::PATH, $payload)->assertOk()->assertJsonPath('data.selected_route_id', null);
        Http::assertNothingSent();
    }
}
