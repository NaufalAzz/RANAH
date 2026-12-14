param(
    [ValidateSet('all', 'api', 'flutter', 'unit', 'integration', 'e2e', 'build')]
    [string]$Category = 'all'
)
$ErrorActionPreference = 'Stop'
$qaRoot = Split-Path $PSScriptRoot -Parent
$results = Join-Path $qaRoot 'qa-results'
New-Item -ItemType Directory -Force $results | Out-Null

function Invoke-Check([string]$Directory, [scriptblock]$Command) {
    Push-Location (Join-Path $qaRoot $Directory)
    try {
        & $Command
        if ($LASTEXITCODE -ne 0) { throw "Pemeriksaan gagal: $Directory ($LASTEXITCODE)" }
    } finally { Pop-Location }
}

try {
if ($Category -in @('all', 'api', 'unit', 'integration')) {
    $suite = if ($Category -eq 'unit') { 'Unit' } elseif ($Category -eq 'integration') { 'Feature' } else { 'Unit,Feature' }
    Invoke-Check 'ranah-api' {
        php artisan test --compact "--testsuite=$suite" --log-junit ../qa-results/api.xml
    }
}
if ($Category -in @('all', 'flutter', 'unit', 'integration')) {
    foreach ($project in @('packages/ranah_accessibility', 'ranah_web', 'ranah_mobile')) {
        $reportName = switch ($project) {
            'packages/ranah_accessibility' { 'shared' }
            'ranah_web' { 'web' }
            'ranah_mobile' { 'mobile' }
        }
        Invoke-Check $project { flutter pub get }
        Invoke-Check $project { flutter analyze --no-pub }
        Invoke-Check $project {
            flutter test --no-pub --concurrency=1 --reporter json | Out-File -Encoding utf8 (Join-Path $results "$reportName.jsonl")
        }
    }
}
if ($Category -in @('all', 'build')) {
    Invoke-Check 'ranah_web' {
        Get-Command flutter -ErrorAction Stop | Out-Null
        # QA default remains local; set RANAH_API_BASE_URL for a staging/production build.
        $apiBase = if ($env:RANAH_API_BASE_URL) { $env:RANAH_API_BASE_URL } else { 'http://127.0.0.1:18000/api' }
        $complaints = if ($env:RANAH_COMPLAINTS_ENABLED) { $env:RANAH_COMPLAINTS_ENABLED } elseif ($env:RANAH_API_BASE_URL) { 'false' } else { 'true' }
        $buildErrorPreference = $ErrorActionPreference
        try {
            # Windows PowerShell otherwise treats captured native warnings as terminating errors.
            $ErrorActionPreference = 'Continue'
            flutter build web --release "--dart-define=RANAH_API_BASE_URL=$apiBase" "--dart-define=RANAH_COMPLAINTS_ENABLED=$complaints" 2>&1 | Tee-Object -FilePath (Join-Path $results 'build-web.log')
        } finally { $ErrorActionPreference = $buildErrorPreference }
    }
}
if ($Category -in @('all', 'e2e')) {
    Invoke-Check '.' { npx playwright test }
}
} finally {
    Invoke-Check '.' { node scripts/qa-report.mjs }
}
