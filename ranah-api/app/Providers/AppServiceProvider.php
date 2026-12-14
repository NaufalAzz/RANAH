<?php

namespace App\Providers;

use App\Services\FootWalkingRoutingProvider;
use App\Services\OpenRouteServiceRoutingService;
use App\Services\ValhallaRoutingService;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use InvalidArgumentException;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        $this->app->bind(FootWalkingRoutingProvider::class, function ($app): FootWalkingRoutingProvider {
            return match (config('services.routing.provider', 'ors')) {
                'ors' => $app->make(OpenRouteServiceRoutingService::class),
                'valhalla' => $app->make(ValhallaRoutingService::class),
                default => throw new InvalidArgumentException('Unsupported routing provider.'),
            };
        });
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        RateLimiter::for('pengaduan', function (Request $request): array {
            $ip = $request->ip();
            $limits = [
                Limit::perMinute(5)->by('menit:'.$ip),
                Limit::perHour(20)->by('jam:'.$ip),
            ];
            $email = $request->input('email_pelapor');
            if (is_string($email) && $email !== '' && strlen($email) <= 254) {
                // Pair with IP so someone cannot exhaust another address's quota from elsewhere.
                $limits[] = Limit::perHour(3)->by('email:'.$ip.':'.hash('sha256', strtolower(trim($email))));
            }

            return $limits;
        });
    }
}
