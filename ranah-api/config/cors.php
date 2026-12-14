<?php

$local = in_array(config('app.env'), ['local', 'testing'], true);
$originPattern = $local ? '#^https?://[a-z0-9.-]+(?::\d+)?\z#i' : '#^https://[a-z0-9.-]+(?::\d+)?\z#i';

return [
    'paths' => ['api/*', 'sanctum/csrf-cookie'],

    'allowed_methods' => ['GET', 'POST', 'OPTIONS'],

    // Production frontend origins must be listed explicitly in the deployment
    // environment. Loopback origins are allowed on any local development port.
    'allowed_origins' => array_values(array_filter(
        array_map('trim', explode(',', (string) env(
            'RANAH_CORS_ALLOWED_ORIGINS',
            '',
        ))),
        static fn (string $origin): bool => preg_match($originPattern, $origin) === 1
            && filter_var($origin, FILTER_VALIDATE_URL) !== false,
    )),

    'allowed_origins_patterns' => $local ? [
        '#^https?://(?:localhost|127\\.0\\.0\\.1|\\[::1\\])(?::\\d+)?$#i',
    ] : [],

    'allowed_headers' => ['*'],

    'exposed_headers' => ['Retry-After'],

    'max_age' => 600,

    'supports_credentials' => false,
];
