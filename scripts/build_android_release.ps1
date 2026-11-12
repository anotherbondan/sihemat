param([Parameter(Mandatory=$true)][string]$ConfigPath, [int]$BuildNumber=5, [switch]$SplitPerAbi)
$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path -Parent $PSScriptRoot
$configFile = (Resolve-Path -LiteralPath $ConfigPath).Path
$config = Get-Content -LiteralPath $configFile -Raw | ConvertFrom-Json
$publicNames = @('API_BASE_URL','AUTH_MODE','FIREBASE_PROJECT_ID','FIREBASE_API_KEY','GOOGLE_SERVER_CLIENT_ID','GOOGLE_IOS_CLIENT_ID','FCM_APP_ID','FCM_SENDER_ID','PUSH_ENABLED','PARTICIPANT_MODE','DESIGN_MODE')
foreach ($entry in $config.PSObject.Properties) {
    if ($entry.Name -notin $publicNames) { throw "Unexpected build setting; backend secrets must stay off the app: $($entry.Name)" }
    if ($entry.Value -is [string] -and $entry.Value -match 'PRIVATE KEY|"private_key"\s*:') {
        throw 'Private service-account material is forbidden in public mobile build configuration.'
    }
}
foreach ($name in @('API_BASE_URL','FIREBASE_PROJECT_ID','FIREBASE_API_KEY','GOOGLE_SERVER_CLIENT_ID','FCM_APP_ID','FCM_SENDER_ID')) {
    if ([string]::IsNullOrWhiteSpace($config.$name)) { throw "Missing public build configuration: $name" }
}
if ($config.AUTH_MODE -ne 'firebase' -or $config.PARTICIPANT_MODE -ne 'true' -or $config.PUSH_ENABLED -ne 'true' -or $config.DESIGN_MODE -eq 'true') {
    throw 'Full participant release requires Firebase, participant mode, push, and no design mode.'
}
$apiUri = [Uri]$config.API_BASE_URL
if ($apiUri.Scheme -ne 'https' -or -not [string]::IsNullOrEmpty($apiUri.UserInfo)) { throw 'HTTPS backend URL is required.' }
$signingFile = Join-Path $taskRoot 'mobile/android/key.properties'
if (-not (Test-Path -LiteralPath $signingFile)) { throw 'Configure the private Android release signing file first.' }
Push-Location (Join-Path $taskRoot 'mobile')
try {
    flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Dependency check failed.' }
    flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'Flutter analysis failed.' }
    flutter test
    if ($LASTEXITCODE -ne 0) { throw 'Flutter tests failed.' }
    # Flutter 3.35 must regenerate the Android plugin registrant in release mode.
    # --no-pub leaves integration_test registered after the checks above (#169336).
    $buildArgs = @('build','apk','--release',"--dart-define-from-file=$configFile",'--build-name=0.1.2',"--build-number=$BuildNumber")
    if ($SplitPerAbi) { $buildArgs += '--split-per-abi' }
    flutter @buildArgs
    if ($LASTEXITCODE -ne 0) { throw 'Release build failed.' }
    $apkPattern = if ($SplitPerAbi) { 'app-*-release.apk' } else { 'app-release.apk' }
    Get-ChildItem build/app/outputs/flutter-apk -Filter $apkPattern | Get-FileHash -Algorithm SHA256
} finally { Pop-Location }
