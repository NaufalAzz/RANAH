$ErrorActionPreference = 'Stop'

$adb = (Get-Command adb.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $adb) {
    $sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME }
    elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT }
    else { Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
    $adb = Join-Path $sdk 'platform-tools/adb.exe'
}
if (-not (Test-Path -LiteralPath $adb)) { throw 'ADB tidak ditemukan. Periksa Android SDK Platform-Tools.' }
$flutter = (Get-Command flutter.bat -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $flutter) { throw 'flutter.bat tidak ditemukan. Tambahkan folder flutter/bin ke PATH.' }

function Get-AdbDevices {
    & $adb devices | ForEach-Object {
        if ($_ -match '^(\S+)\s+device\s*$') { $Matches[1] }
    }
    if ($LASTEXITCODE -ne 0) { throw 'Gagal membaca daftar perangkat ADB.' }
}

$devices = @(Get-AdbDevices)
$usb = @($devices | Where-Object { $_ -notmatch ':|^emulator-' })
if ($usb.Count -gt 1) { throw 'Colok satu HP saja untuk USB debugging.' }
if ($usb.Count -eq 1) {
    $phoneIp = & $adb -s $usb[0] shell ip -4 addr show wlan0 | ForEach-Object {
        if ($_ -match '\binet (\d+\.\d+\.\d+\.\d+)/') { $Matches[1] }
    } | Select-Object -First 1
    if (-not $phoneIp) { throw 'IP Wi-Fi HP tidak ditemukan. Sambungkan HP ke Wi-Fi yang sama dengan laptop.' }
    $device = "${phoneIp}:5555"
    if ($device -notin $devices) {
        & $adb -s $usb[0] tcpip 5555
        if ($LASTEXITCODE -ne 0) { throw 'Gagal mengaktifkan ADB lewat Wi-Fi.' }
        for ($attempt = 0; $attempt -lt 5; $attempt++) {
            & $adb connect $device | Out-Host
            if ($device -in @(Get-AdbDevices)) { break }
            Start-Sleep -Seconds 1
        }
        if ($device -notin @(Get-AdbDevices)) { throw "ADB Wi-Fi gagal terhubung ke $device. Jangan cabut USB dulu." }
    }
} else {
    $wireless = @($devices | Where-Object { $_ -match ':|\._adb-tls-connect\._tcp\.?$' })
    if ($wireless.Count -ne 1) { throw 'Colok satu HP dan izinkan USB debugging, atau sambungkan satu HP lewat ADB Wi-Fi.' }
    $device = $wireless[0]
}

& (Join-Path $PSScriptRoot 'ranah.ps1') start
$backend = 'http://127.0.0.1:8000'
try {
    $null = Invoke-WebRequest "$backend/up" -UseBasicParsing -TimeoutSec 5
} catch {
    throw 'Backend belum merespons di port 8000. Periksa log ranah-api/storage/logs/ranah-api.*.log.'
}

& $adb -s $device reverse tcp:8000 tcp:8000
if ($LASTEXITCODE -ne 0) { throw "Gagal meneruskan port API ke HP lewat $device." }
Write-Host "API web dan HP: $backend/api"
Write-Host "ADB Wi-Fi: $device. Setelah Flutter jalan, kabel USB boleh dicabut."

Push-Location (Join-Path $PSScriptRoot 'ranah_mobile')
try {
    & $flutter run -d $device "--dart-define=RANAH_API_BASE_URL=$backend/api"
    if ($LASTEXITCODE -ne 0) { throw "flutter run gagal (exit $LASTEXITCODE)." }
} finally {
    Pop-Location
}
