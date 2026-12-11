$ErrorActionPreference = 'Stop'

$flutter = (Get-Command flutter.bat -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $flutter) { throw 'flutter.bat tidak ditemukan. Tambahkan folder flutter/bin ke PATH.' }

& (Join-Path $PSScriptRoot 'ranah.ps1') start
$backend = 'http://127.0.0.1:8000'
try {
    $null = Invoke-WebRequest "$backend/up" -UseBasicParsing -TimeoutSec 5
} catch {
    throw 'Backend belum merespons di port 8000. Periksa log ranah-api/storage/logs/ranah-api.*.log.'
}

Write-Host "API web: $backend/api"
Push-Location (Join-Path $PSScriptRoot 'ranah_web')
try {
    & $flutter run -d chrome "--dart-define=RANAH_API_BASE_URL=$backend/api"
    if ($LASTEXITCODE -ne 0) { throw "flutter run gagal (exit $LASTEXITCODE)." }
} finally {
    Pop-Location
}
