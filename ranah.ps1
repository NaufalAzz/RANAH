param(
    [ValidateSet('start', 'status', 'restart', 'stop')]
    [string]$Action = 'start',
    [ValidateRange(1, 65535)]
    [int]$Port = 8000,
    [switch]$Lan
)

$ErrorActionPreference = 'Stop'
$api = Join-Path $PSScriptRoot 'ranah-api'
$logs = Join-Path $api 'storage/logs'
$stateFile = Join-Path $logs 'ranah-backend.json'
$services = @{
    api = @('artisan', 'serve', '--tries=0', '--no-reload', '--no-interaction')
    scheduler = @('artisan', 'schedule:work', '--no-interaction')
}

function Get-RunningProcess($record) {
    $process = Get-Process -Id $record.pid -ErrorAction SilentlyContinue
    if ($process -and $process.StartTime.ToFileTimeUtc().ToString() -eq $record.started) {
        $process
    }
}

function Stop-Backend {
    foreach ($record in $records) {
        $process = Get-RunningProcess $record
        if ($process) {
            taskkill.exe /PID $process.Id /T /F | Out-Host
            if ($LASTEXITCODE -ne 0 -and (Get-RunningProcess $record)) {
                throw "Gagal menghentikan $($record.name)."
            }
        }
    }
    if (Test-Path $stateFile) { Remove-Item $stateFile }
}

New-Item -ItemType Directory -Path $logs -Force | Out-Null
$lock = [IO.File]::Open("$stateFile.lock", 'OpenOrCreate', 'ReadWrite', 'None')
try {
    $records = @()
    if (Test-Path $stateFile) { $records = @(Get-Content $stateFile -Raw | ConvertFrom-Json) }
    $running = @($records | Where-Object { Get-RunningProcess $_ })

    if ($Action -eq 'status') {
        foreach ($name in @('api', 'scheduler')) {
            $record = $running | Where-Object name -eq $name
            if ($record) { Write-Host "${name}: berjalan (PID $($record.pid))" }
            else { Write-Host "${name}: berhenti" }
        }
        return
    }
    if ($Action -in 'stop', 'restart') { Stop-Backend }
    if ($Action -eq 'stop') { return }
    if ($Action -eq 'start' -and $running.Count -gt 0) {
        if ($running.Count -ne $services.Count) { throw 'Backend berjalan sebagian. Jalankan .\ranah.ps1 restart.' }
        Write-Host 'Backend sudah berjalan. Gunakan restart untuk menerapkan perubahan.'
        return
    }

    $php = (Get-Command php -CommandType Application).Source
    if (!(Test-Path "$api/.env") -or !(Test-Path "$api/vendor/autoload.php")) {
        throw 'Siapkan ranah-api/.env dan jalankan composer install di ranah-api terlebih dahulu.'
    }
    Push-Location $api
    try {
        & $php artisan migrate --no-interaction
        if ($LASTEXITCODE -ne 0) { throw 'Migrasi gagal. Periksa konfigurasi database dan layanan MySQL Laragon.' }
    } finally { Pop-Location }

    $bindAddress = if ($Lan) { '0.0.0.0' } else { '127.0.0.1' }
    $services.api += "--host=$bindAddress", "--port=$Port"
    $records = @()
    try {
        foreach ($name in @('api', 'scheduler')) {
            $process = Start-Process $php -ArgumentList $services[$name] -WorkingDirectory $api `
                -WindowStyle Hidden -PassThru -RedirectStandardOutput "$logs/ranah-$name.out.log" `
                -RedirectStandardError "$logs/ranah-$name.err.log"
            $records += @{ name = $name; pid = $process.Id; started = $process.StartTime.ToFileTimeUtc().ToString() }
            ConvertTo-Json -InputObject $records | Set-Content $stateFile
            if ($process.WaitForExit(1200)) { throw "$name gagal berjalan. Lihat $logs/ranah-$name.err.log dan .out.log." }
        }
    } catch {
        Stop-Backend
        throw
    }
    Write-Host "Backend berjalan di ${bindAddress}:$Port. Log: $logs/ranah-*.log"
} finally { $lock.Dispose() }
