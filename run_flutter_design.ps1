param(
    [string]$Device = "chrome",
    [string]$ApiBaseUrl = "http://127.0.0.1:8000"
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$mobileRoot = Join-Path $projectRoot "mobile"

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw "Flutter tidak ditemukan di PATH. Instal Flutter atau buka terminal Flutter terlebih dahulu."
}

if (-not (Test-Path (Join-Path $mobileRoot "pubspec.yaml"))) {
    throw "Folder mobile Flutter tidak ditemukan: $mobileRoot"
}

Push-Location $mobileRoot
try {
    Write-Host "Memeriksa device Flutter..." -ForegroundColor Cyan
    $devices = flutter devices --machine | ConvertFrom-Json
    $selected = $devices | Where-Object { $_.id -eq $Device } | Select-Object -First 1

    if ($null -eq $selected) {
        Write-Host "Device '$Device' tidak ditemukan." -ForegroundColor Yellow
        Write-Host "Device yang tersedia:" -ForegroundColor Yellow
        flutter devices
        throw "Jalankan emulator terlebih dahulu atau panggil script dengan -Device <device-id>."
    }

    Write-Host "Menjalankan HEBAT pada $($selected.name)..." -ForegroundColor Green
    if ($Device -eq "chrome") {
        Write-Host "Mode browser: UI dapat dicek, tetapi voice native Android tidak aktif." -ForegroundColor DarkGray
    }
    Write-Host "API: $ApiBaseUrl" -ForegroundColor DarkGray
    Write-Host "Auth: disabled (mode desain lokal)" -ForegroundColor DarkGray

    flutter pub get --enforce-lockfile
    flutter run `
        -d $Device `
        --dart-define=AUTH_MODE=disabled `
        --dart-define=DESIGN_MODE=true `
        --dart-define=API_BASE_URL=$ApiBaseUrl
}
finally {
    Pop-Location
}
